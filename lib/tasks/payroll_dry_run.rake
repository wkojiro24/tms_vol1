require "roo"

namespace :payroll do
  desc "Dry-run: headers/candidates. args: path, name_col, dept_col, hire_col, start_headers_csv"
  task :dry_run, [:path, :name_col, :dept_col, :hire_col, :start_headers_csv] => :environment do |_, args|
    abort "path required" unless args[:path]
    name_h  = args[:name_col]      || "氏名"
    dept_h  = args[:dept_col]      || "所属"
    hire_h  = args[:hire_col]      || "入社日"
    start_candidates = (args[:start_headers_csv] || "基本給,本給,総支給,支給合計,課税支給合計").split(",").map(&:strip)

    x = Roo::Spreadsheet.open(args[:path], extension: :xlsx)
    sh = x.sheet(0)

    window_r = [50, sh.last_row].min
    window_c = [50, sh.last_column].min
    mat = (1..window_r).map { |r| (1..window_c).map { |c|
      v = sh.cell(r,c); v.nil? ? "" : v.to_s.strip
    }}

    # 正規化（全角/半角スペース除去、長音類をハイフンに寄せる）
    normalize = ->(s) { s.to_s.gsub(/[ \t　]/, "").tr("‐－―–—", "-") }

    # --- クロス表判定（行内のどこかに「項目名」/「内訳」） ---
    header_row_idx = nil
    item_col_idx   = nil
    (1..window_r).each do |r|
      row = mat[r-1]
      c = row.index { |v| ["項目名","内訳"].include?(v) }
      if c
        header_row_idx = r
        item_col_idx   = c + 1  # 1始まり
        break
      end
    end

    mode = header_row_idx ? :crosstab : :row_header

    if mode == :row_header
      tokens = [name_h, dept_h, hire_h, "社員番号", "社員No", "従業員番号", "基本給", "本給", "総支給", "支給合計", "控除"]
      best = -1
      (1..window_r).each do |r|
        row = mat[r-1]
        next if row.all?(&:empty?)
        str_count = row.count { |c| c.match?(/[^\d,\.\s]/) }
        score = str_count + row.sum { |c| tokens.any? { |t| !t.empty? && c.include?(t) } ? 2 : 0 }
        if score > best
          best = score
          header_row_idx = r
        end
      end
    end

    puts "検出モード: #{mode == :crosstab ? "クロス表（項目×社員）" : "横並び（1行ヘッダー）"}"
    puts "検出したヘッダー行: #{header_row_idx} 行目（1始まり）"

    if mode == :crosstab
      header_row = mat[header_row_idx-1]
      emp_names = header_row[item_col_idx..-1].reject(&:empty?)
      emp_codes = []
      if header_row_idx > 1
        prev_row = mat[header_row_idx-2]
        emp_codes = prev_row[item_col_idx-1..(item_col_idx-1 + emp_names.size - 1)].map { |v| v.to_s =~ /\d/ ? v : "" }
      end
      puts "社員（列ヘッダー）: #{emp_names.join(', ')}"
      puts "社員番号（上行推定）: #{emp_codes.join(', ')}" unless emp_codes.all?(&:empty?)

      # 開始行：項目名列の値を正規化して、候補（正規化）に部分一致
      norm_cands = start_candidates.map(&normalize)
      start_row_idx = (header_row_idx+1..window_r).find do |r|
        v = normalize.(mat[r-1][item_col_idx-1])
        !v.empty? && norm_cands.any? { |cand| v.include?(cand) }
      end
      if start_row_idx.nil?
        puts "開始ヘッダ候補: #{start_candidates.join(', ')}"
        abort "!! 開始行が見つかりません（項目名列に上記のいずれかが必要）"
      end
      start_label = mat[start_row_idx-1][item_col_idx-1]
      puts "採用開始行: #{start_label}（#{start_row_idx} 行目 / 項目名列 #{item_col_idx}）"

      # 項目見出し一覧（開始行から下方向に、空セルが出るまで）
      item_labels = []
      (start_row_idx..window_r).each do |r|
        v = mat[r-1][item_col_idx-1]
        break if v.empty?
        item_labels << v
      end
      puts "\n== 取り込み候補（項目名：#{start_label}以降・縦方向）=="
      item_labels.each { |h| puts " - #{h}" }

    else
      headers = sh.row(header_row_idx).map { |h| (h || "").to_s.strip }
      puts "== ヘッダー一覧 =="
      headers.each_with_index { |h,i| puts "%3d: %s" % [i+1, h] }
      norm_headers = headers.map(&normalize)
      norm_cands   = start_candidates.map(&normalize)
      idx = norm_headers.index { |h| norm_cands.any? { |c| h.include?(c) } }
      if idx
        start_h = headers[idx]
        puts "開始ヘッダ候補: #{start_candidates.join(', ')}"
        puts "採用: #{start_h}（列#{idx+1}）"
        pay_headers = headers[idx..].reject(&:empty?)
        puts "\n== 取り込み候補（開始列から右）=="
        pay_headers.each { |h| puts " - #{h}" }
      else
        puts "開始ヘッダ候補: #{start_candidates.join(', ')}"
        abort "!! 開始ヘッダが見つかりません。候補に実データの見出しを追加して再実行してください。"
      end
    end

    puts "\nDry-run 完了"
  end
end
