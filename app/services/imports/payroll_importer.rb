# app/services/imports/payroll_importer.rb
# frozen_string_literal: true

require "roo"
require "securerandom"

module Imports
  class PayrollImporter
    # 取込結果
    Result = Struct.new(
      :created, :updated, :skipped, :warnings, :errors,
      :period_from_file, :period_mode,
      keyword_init: true
    ) do
      def hard_error? = errors.any? { |e| e[:hard] }
      def to_h
        {
          created: created,
          updated: updated,
          skipped: skipped,
          warnings: warnings,
          errors: errors,
          period_from_file: period_from_file&.strftime("%Y-%m"),
          period_mode: period_mode
        }
      end
    end

    # ---------- 定数 ----------
    PERIOD_RE = %r{
      (?:                             # 例: 2025年 8月 / 2025 年 8 月
        (20\d{2})\p{Space}*年\p{Space}*([01]?\d)\p{Space}*月
      )
      |
      (?:                             # 例: 2025.08 / 2025-08 / 2025/08
        (20\d{2})[\/\.\-]([01]?\d)
      )
    }ux

    SUMMARY_RE  = /\A([0-9０-９]+名|合計|小計|計)\z/
    NON_NAME_RE = /(株式会社|有限会社|作成|支給控除|一覧表|度給与|合計|小計|計)/
    NAME_SPACE  = /\p{Space}/

    # ---------- 初期化 ----------
    def initialize(io, period_mode: "ignore", expected_period: nil)
      @io              = io
      @period_mode     = period_mode.to_s
      @expected_period = expected_period
      @inferred_dept   = infer_department_from_filename
    end

    # ---------- メイン ----------
    def call
      created = updated = skipped = 0
      warnings = []
      errors   = []

      x = Roo::Spreadsheet.open(@io, extension: extname(@io))
      sheet = x.sheet(0)

      file_period = detect_period(sheet)

      case @period_mode
      when "strict"
        if file_period.nil?
          errors << { message: "対象月をファイルから特定できません（厳密一致）", row: nil, hard: true }
          return Result.new(created:, updated:, skipped:, warnings:, errors:, period_from_file: nil, period_mode: @period_mode)
        end
        if @expected_period && file_period != @expected_period
          errors << { message: "UI指定月（#{fmt(@expected_period)}）とファイル内月（#{fmt(file_period)}）が一致しません（厳密一致）", row: nil, hard: true }
          return Result.new(created:, updated:, skipped:, warnings:, errors:, period_from_file: file_period, period_mode: @period_mode)
        end
      when "warn"
        if file_period.nil?
          warnings << { message: "対象月をファイルから特定できませんでした（警告モード）", row: nil }
        elsif @expected_period && file_period != @expected_period
          warnings << { message: "UI指定月（#{fmt(@expected_period)}）とファイル内月（#{fmt(file_period)}）が一致しません（警告）", row: nil }
        end
      when "ignore"
        # 前段で月チェック済み前提
      end

      # ---- ヘッダ行推定 ----
      header_row_idx = 1
      1.upto([20, sheet.last_row].min) do |r|
        row = Array(sheet.row(r)).map { |v| v.to_s.strip }
        if row.any? { |v| v.include?("氏名") || v.downcase.include?("name") } ||
           row.any? { |v| v.include?("項目名") || v.include?("内訳") }
          header_row_idx = r
          break
        end
      end

      headers = Array(sheet.row(header_row_idx)).map { |v| v.to_s.strip }
      pivot_mode = headers.any? { |h| h.include?("項目名") || h.include?("内訳") }

      target_period = file_period || @expected_period || Date.today.beginning_of_month

      if pivot_mode
        # ================= ピボット表（縦=項目/横=社員） =================
        item_col = headers.index { |h| h.include?("項目名") || h.include?("内訳") } || 0

        # 2段ヘッダ結合
        next_row = (header_row_idx + 1) <= sheet.last_row ? Array(sheet.row(header_row_idx + 1)) : []
        col_labels = headers.each_with_index.map do |h, idx|
          h2    = next_row[idx].to_s.strip
          label = [h, h2].reject(&:blank?).join(" ").gsub(/\u3000/, " ").gsub(/\s+/, " ").strip
          [idx, label]
        end

        # 社員列候補
        employee_cols = col_labels.select do |idx, label|
          next false if idx == item_col
          next false if label.blank?
          next false if label =~ NON_NAME_RE
          next false if label.match?(/\A\d+\z/)
          true
        end

        # データ行
        (header_row_idx + 1).upto(sheet.last_row) do |r|
          row = Array(sheet.row(r))
          item_label = row[item_col].to_s.strip
          next if item_label.blank?
          norm = item_label.gsub(NAME_SPACE, "")
          next if SUMMARY_RE.match?(norm)

          pit = PayItemType.find_or_create_by!(name: item_label)

          employee_cols.each do |idx, emp_label|
            employee = resolve_employee_from_label(emp_label)
            amount   = parse_amount(row[idx])
            next if amount.nil?

            payroll = ensure_payroll(employee.id, target_period)
            upsert_entry(payroll.id, pit.id, amount, created, updated, skipped)
            created, updated, skipped = @c, @u, @s
          end
        end

      else
        # ================= 縦持ち表（氏名列あり） =================
        name_col = headers.index { |h| h.include?("氏名") || h.downcase.include?("name") } || 0
        item_headers = headers.each_with_index.filter_map { |h, idx| idx == name_col ? nil : [idx, h.presence || "項目#{idx}"] }

        (header_row_idx + 1).upto(sheet.last_row) do |r|
          row  = Array(sheet.row(r))
          name = row[name_col].to_s
          norm = name.gsub(NAME_SPACE, "")
          next if name.blank? || SUMMARY_RE.match?(norm)

          employee = resolve_employee_from_label(name)
          payroll  = ensure_payroll(employee.id, target_period)

          item_headers.each do |idx, label|
            amount = parse_amount(row[idx])
            next if amount.nil?

            pit   = PayItemType.find_or_create_by!(name: label)
            upsert_entry(payroll.id, pit.id, amount, created, updated, skipped)
            created, updated, skipped = @c, @u, @s
          end
        end
      end

      Result.new(
        created: created,
        updated: updated,
        skipped: skipped,
        warnings: warnings,
        errors: errors,
        period_from_file: file_period,
        period_mode: @period_mode
      )
    end

    private

    # ===== Payroll の「対象月」カラムを自動検出 =====
    def payroll_period_column
      @payroll_period_column ||= begin
        cols = Payroll.column_names
        %w[period month year_month ym].find { |c| cols.include?(c) } || "period"
      end
    end

    # カラム型に合わせて値を用意（date/datetime → Date、それ以外 → "YYYY-MM"）
    def payroll_period_value(date)
      col_type = Payroll.columns_hash[payroll_period_column]&.type
      case col_type
      when :date, :datetime
        date
      else
        date.strftime("%Y-%m")
      end
    end

    # Payroll を社員×月で取得/新規作成
    def ensure_payroll(employee_id, period_date)
      attrs = { employee_id: employee_id, payroll_period_column.to_sym => payroll_period_value(period_date) }
      pr = Payroll.find_or_initialize_by(attrs)
      pr.save! if pr.new_record?
      pr
    end

    # Entry の upsert（件数カウントもここで）
    def upsert_entry(payroll_id, pay_item_type_id, amount, c, u, s)
      entry = PayrollEntry.find_or_initialize_by(payroll_id:, pay_item_type_id:)
      prev  = entry.amount
      entry.amount = amount
      if entry.new_record?
        entry.save!
        @c, @u, @s = c + 1, u, s
      else
        if prev != amount
          entry.save!
          @c, @u, @s = c, u + 1, s
        else
          @c, @u, @s = c, u, s + 1
        end
      end
    end

    # ----- 部署の推定（本社/東京/川崎/仙台/九州/小名浜 のみ）-----
    def infer_department_from_filename
      name = if @io.respond_to?(:original_filename)
               @io.original_filename.to_s
             else
               File.basename(@io.to_s)
             end
      n = name.tr("　", " ").gsub(/\s+/, " ")

      return "本社"   if n.include?("本社")
      return "東京"   if n.include?("東京")
      return "川崎"   if n.include?("川崎")
      return "仙台"   if n.include?("仙台")
      return "九州"   if n.include?("九州")
      return "小名浜" if n.include?("小名浜")

      "本社"
    end

    # ラベルから社員を解決（見つからなければ自動作成）
    def resolve_employee_from_label(label)
      emp_name = label.to_s.strip
      emp_code = emp_name[/\A(\d{3,})/, 1]         # 先頭の数字を社員コードとみなす
      emp_key  = emp_name.gsub(NAME_SPACE, "")     # 空白差吸収キー

      employee = nil
      employee ||= Employee.find_by(code: emp_code) if emp_code.present?
      employee ||= Employee.find_by(name: emp_name)
      employee ||= Employee.all.find { |e| e.name.to_s.gsub(NAME_SPACE, "") == emp_key }

      unless employee
        clean_name = emp_name
        clean_name = clean_name.sub(/\A#{Regexp.escape(emp_code)}\p{Space}*/u, "") if emp_code.present?
        employee = Employee.create!(
          code: (emp_code.presence || SecureRandom.hex(3)),
          name: clean_name,
          department: @inferred_dept
        )
      else
        if employee.respond_to?(:department) && employee.department.blank?
          employee.update_column(:department, @inferred_dept)
        end
      end

      employee
    end

    # Roo 用拡張子
    def extname(io)
      if io.respond_to?(:original_filename)
        File.extname(io.original_filename).delete(".")
      else
        File.extname(io.to_s).delete(".")
      end
    end

    # 年月検出（「給与/度給与/支給控除/一覧表」優先、作成日は除外）
    def detect_period(sheet)
      prefer = %r{(20\d{2})\p{Space}*年\p{Space}*([01]?\d)\p{Space}*月\p{Space}*度?}u

      # 優先パス
      1.upto([80, sheet.last_row].min) do |r|
        text = normalized_row_text(sheet, r)
        next if text.blank?
        next unless text.match?(/(給与|度給与|支給控除|一覧表)/)
        next if text.include?("作成")
        if (m = text.match(prefer))
          y, mon = m[1].to_i, m[2].to_i
          return Date.new(y, mon, 1) if y.positive? && (1..12).include?(mon)
        end
      end

      # 汎用パス（作成は除外）
      1.upto([80, sheet.last_row].min) do |r|
        text = normalized_row_text(sheet, r)
        next if text.blank? || text.include?("作成")
        if (m = text.match(PERIOD_RE))
          y   = (m[1] || m[3]).to_i
          mon = (m[2] || m[4]).to_i
          return Date.new(y, mon, 1) if y.positive? && (1..12).include?(mon)
        end
      end
      nil
    end

    def normalized_row_text(sheet, row_index)
      raw = Array(sheet.row(row_index)).compact.map(&:to_s).join(" ")
      raw.tr("０１２３４５６７８９", "0123456789")
         .gsub(/\u3000/, " ")
         .gsub(/\s+/, " ")
         .strip
    end

    # 金額正規化
    def parse_amount(val)
      return nil if val.nil?
      s = val.to_s.gsub(/[,\s]/, "")
      return nil if s.blank?
      Integer(s)
    rescue ArgumentError
      begin
        Float(s).round
      rescue ArgumentError
        nil
      end
    end

    def fmt(date)
      date&.strftime("%Y-%m")
    end
  end
end
