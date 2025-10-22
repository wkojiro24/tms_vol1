require "roo"

namespace :payroll do
  # クロス表（項目名×社員列）を検出して一覧表示するだけ。DBへは書き込まない。
  # 使い方: bin/rake 'payroll:preview_crosstab[/path/to/file.xlsx]'
  task :preview_crosstab, [:path] => :environment do |_, args|
    abort "path required" unless args[:path]
    x  = Roo::Spreadsheet.open(args[:path], extension: :xlsx)
    sh = x.sheet(0)

    wr = [sh.last_row, 200].min
    wc = [sh.last_column, 200].min
    cell = ->(r,c){ v=sh.cell(r,c); v.nil? ? "" : v.to_s.strip }

    # 行内のどこかに「項目名」/「内訳」がある行をヘッダー行とする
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

    # 社員名は「項目名」セルの右側を右端まで
    emp_names = (item_col+1..wc).map{ |c| cell.(header_row, c) }.take_while{ |s| !s.empty? }
    # 1つ上の行が社員番号なら拾う（数字を含むセルを採用）
    emp_codes = []
    if header_row > 1
      emp_codes = (item_col+1..item_col+emp_names.size).map{ |c|
        v = cell.(header_row-1, c)
        v =~ /\d/ ? v : ""
      }
    end

    # 項目名は ヘッダー行の下から空行まで（項目列のみ）
    items = []
    (header_row+1..wr).each do |r|
      v = cell.(r, item_col)
      break if v.empty?
      items << v
    end

    puts "=== PREVIEW ==="
    puts "ヘッダー行: #{header_row}, 項目名列: #{item_col}"
    puts "社員数: #{emp_names.size}"
    emp_names.each_with_index do |n,i|
      code = emp_codes[i].to_s
      puts " - #{i+1}: #{n}#{code.empty? ? "" : " (#{code})"}"
    end
    puts "\n項目数: #{items.size}"
    items.first(30).each_with_index { |it,i| puts " [#{i+1}] #{it}" }
    puts "…(#{items.size-30} more)" if items.size > 30

    puts "\n※ このプレビューは読み取りのみ。DBには書き込みません。"
  end
end
