require "roo"

namespace :payroll do
  # クロス表（項目名×社員列）をDBへ取り込み
  # 使い方: bin/rake 'payroll:import_crosstab[/path/to/file.xlsx,YYYY-MM]'
  task :import_crosstab, [:path, :period_month] => :environment do |_, args|
    abort "path required"         unless args[:path]
    period = args[:period_month] or abort "period_month required (e.g. 2025-09)"

    x  = Roo::Spreadsheet.open(args[:path], extension: :xlsx)
    sh = x.sheet(0)

    wr = [sh.last_row, 200].min
    wc = [sh.last_column, 200].min
    cell = ->(r,c){ v = sh.cell(r,c); v.nil? ? "" : v.to_s.strip }

    # 行内のどこかに「項目名/内訳」がある行＝ヘッダー行、同じ行のその列＝項目名列
    header_row = nil
    item_col   = nil
    (1..wr).each do |r|
      (1..wc).each do |c|
        v = cell.(r,c)
        if v == "項目名" || v == "内訳"
          header_row = r
          item_col   = c
          break
        end
      end
      break if header_row
    end
    abort "項目名/内訳 の行が見つかりませんでした" unless header_row

    # 社員名（項目名セルの右側、空白まで）
    emp_names = (item_col+1..wc).map { |c| cell.(header_row, c) }.take_while { |s| !s.empty? }

    # 上行が社員番号なら拾う（数字を含むセルのみ）
    emp_codes =
      if header_row > 1
        (item_col+1..item_col+emp_names.size).map { |c|
          v = cell.(header_row-1, c)
          v =~ /\d/ ? v : ""
        }
      else
        Array.new(emp_names.size, "")
      end

    # 項目名（項目名列を下へ、空行まで）
    items = []
    (header_row+1..wr).each do |r|
      v = cell.(r, item_col)
      break if v.empty?
      items << [r, v] # [行番号, 項目名]
    end
    abort "項目名が見つかりませんでした" if items.empty?

    # 取り込み対象の社員列（「○名」「合計/小計/計」は除外）
    target_cols = []
    emp_names.each_with_index do |ename, i|
      # すべての空白（半角/全角/NBSP等）を除去
      name_norm = ename.to_s.gsub(/\p{Space}/, "")

      # 「9名」「７名」「合計」「小計」「計」などの集計列は除外（全角数字にも対応）
      next if name_norm.match?(/\A([0-9０-９]+名|合計|小計|計)\z/)

      target_cols << [item_col + 1 + i, ename, emp_codes[i]]
    end


    puts "== Import Start =="
    puts "file: #{args[:path]}"
    puts "period: #{period}"
    puts "header_row: #{header_row}, item_col: #{item_col}"
    puts "employees: #{target_cols.size} / raw=#{emp_names.size}"
    puts "items: #{items.size}"

    # PayItemType を事前に作成
    type_id_map = {}
    items.each do |(_, label)|
      type = PayItemType.find_or_create_by!(name: label)
      type_id_map[label] = type.id
    end

    # 各社員列を取り込み
    target_cols.each do |col, ename, ecode|
      emp =
        if !ecode.to_s.strip.empty?
          Employee.where(code: ecode.to_s.strip).first_or_initialize
        else
          Employee.where(name: ename.to_s.strip).first_or_initialize
        end
      emp.name ||= ename
      emp.save! if emp.changed?

      payroll = Payroll.where(employee_id: emp.id, period_month: period).first_or_create!

      # この月のエントリは入れ直し
      PayrollEntry.where(payroll_id: payroll.id).delete_all

      entries = []
      items.each do |row_idx, label|
        raw = cell.(row_idx, col)
        amount =
          case raw
          when NilClass then 0
          when Numeric  then raw.to_i
          else raw.to_s.gsub(/[,\s　]/, "").sub(/\.\d+$/, "").to_i
          end
        next if amount == 0
        entries << { payroll_id: payroll.id, pay_item_type_id: type_id_map[label], amount: amount }
      end
      PayrollEntry.insert_all(entries) unless entries.empty?

      code_tag = ecode.to_s.strip.empty? ? "" : " (#{ecode})"
      puts "  - #{ename}#{code_tag} : #{entries.size} items"
    end

    puts "== Done =="
  end
end
