# app/controllers/imports_controller.rb
class ImportsController < ApplicationController
  require "roo"

  # 取込フォーム
  def new; end

  # 対象月が一致しなければ即エラーで中断。一致したらそのまま取り込む。
  def create
    files_param  = params[:files] || []
    files        = Array.wrap(files_param).compact.reject(&:blank?)
    target_month = params[:target_month].presence

    unless files.any?
      redirect_to new_import_path, alert: "ファイルが選択されていません。" and return
    end
    unless target_month&.match?(/\A\d{4}-\d{2}\z/)
      redirect_to new_import_path, alert: "対象月は YYYY-MM 形式で入力してください。" and return
    end

    y, m = target_month.split("-").map!(&:to_i)
    expected_period = Date.new(y, m, 1)

    # まず全ファイルの対象月を検証（不一致が1つでもあれば即エラーで戻す）
    files.each do |file|
      file_period = detect_period_from_spreadsheet(file)
      if file_period.nil?
        redirect_to new_import_path,
          alert: "#{original_name(file)}：ファイル内の対象月を特定できません。" and return
      end
      if file_period != expected_period
        redirect_to new_import_path,
          alert: "#{original_name(file)}：対象月（#{expected_period.strftime('%Y-%m')}）と" \
                 "ファイル内月（#{file_period.strftime('%Y-%m')}）が一致しません。" and return
      end
    end

    # ここまで来たら全ファイルが一致 → 実取り込み
    total_created = total_updated = total_skipped = 0
    files.each do |file|
      result = Imports::PayrollImporter
                 .new(file, period_mode: "ignore", expected_period: expected_period)
                 .call
      total_created += result.created
      total_updated += result.updated
      total_skipped += result.skipped
    end

    redirect_to employees_path,
      notice: "取り込み完了：作成 #{total_created} / 更新 #{total_updated} / スキップ #{total_skipped}"
  end

  private

  # 表示名
  def original_name(uploaded)
    uploaded.respond_to?(:original_filename) ? uploaded.original_filename : File.basename(uploaded.to_s)
  end

  # ===== 月の検出（コントローラ内の超シンプル版：保存処理は行わない） =====
  PERIOD_RE = %r{
    (?:                             # 例: 2025年 8月 / 2025 年 8 月（全角スペースOK）
      (20\d{2})\p{Space}*年\p{Space}*([01]?\d)\p{Space}*月
    )
    |
    (?:                             # 例: 2025.08 / 2025-08 / 2025/08
      (20\d{2})[\/\.\-]([01]?\d)
    )
  }ux

  # 「度給与/給与/支給控除」を含む行を最優先。作成日は除外。
  def detect_period_from_spreadsheet(file)
    x = Roo::Spreadsheet.open(file, extension: extname_for(file))
    sheet = x.sheet(0)

    # 1) 優先的に「給与」「度給与」「支給控除」「一覧表」を含む行をチェック
    1.upto([80, sheet.last_row].min) do |r|
      text = normalized_row_text(sheet, r)
      next if text.blank?
      next unless text.match?(/(給与|度給与|支給控除|一覧表)/)
      next if text.include?("作成") # 作成日は対象外
      if (m = text.match(PERIOD_RE))
        y = (m[1] || m[3]).to_i
        mth = (m[2] || m[4]).to_i
        return Date.new(y, mth, 1) if y.positive? && (1..12).include?(mth)
      end
    end

    # 2) 汎用チェック（作成日は引き続き除外）
    1.upto([80, sheet.last_row].min) do |r|
      text = normalized_row_text(sheet, r)
      next if text.blank? || text.include?("作成")
      if (m = text.match(PERIOD_RE))
        y = (m[1] || m[3]).to_i
        mth = (m[2] || m[4]).to_i
        return Date.new(y, mth, 1) if y.positive? && (1..12).include?(mth)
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

  def extname_for(uploaded)
    if uploaded.respond_to?(:original_filename)
      File.extname(uploaded.original_filename).delete(".")
    else
      File.extname(uploaded.to_s).delete(".")
    end
  end
end
