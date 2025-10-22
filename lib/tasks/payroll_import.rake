require "roo"

namespace :payroll do
  desc "Import payroll by header names. args: path, period_month, empcode_col, name_col, dept_col, hire_col, start_header"
  task :import, [:path, :period_month, :empcode_col, :name_col, :dept_col, :hire_col, :start_header] => :environment do |_, args|
    abort "path required" unless args[:path]
    period     = args[:period_month] || (puts "period_month required"; exit 1)
    empcode_h  = args[:empcode_col]  || "社員番号"
    name_h     = args[:name_col]     || "氏名"
    dept_h     = args[:dept_col]     || "所属"
    hire_h     = args[:hire_col]     || "入社日"
    start_h    = args[:start_header] || "基本給"   # ここから右が項目群

    x = Roo::Spreadsheet.open(args[:path], extension: :xlsx)
    sheet = x.sheet(0)

    headers = sheet.row(1).map { |h| (h || "").to_s.strip }
    # 1行目で見つからないときは先頭20行から“それっぽい行”をヘッダーに採用
    if [empcode_h, name_h, dept_h, hire_h, start_h].any? { |h| !headers.include?(h) }
      (0..19).each do |r|
        row = sheet.row(r+1).map { |h| (h || "").to_s.strip }
        next if row.compact.empty?
        headers = row
        break if headers.include?(name_h) || headers.include?(empcode_h) || headers.include?(start_h)
      end
    end

    h_index = ->(label) { headers.index(label) }
    idx_code  = h_index.(empcode_h)
    idx_name  = h_index.(name_h)
    idx_dept  = h_index.(dept_h)
    idx_hire  = h_index.(hire_h)
    idx_start = h_index.(start_h)

    abort "開始ヘッダー '#{start_h}' が見つかりません" unless idx_start
    abort "キー列（社員番号 or 氏名+所属）が見つかりません" if !idx_code && (!idx_name || !idx_dept)

    pay_headers = headers[idx_start..].compact.map(&:to_s).map(&:strip).reject(&:empty?)
    puts "取り込み対象項目: #{pay_headers.join(', ')}"

    type_map = {}
    pay_headers.each do |hn|
      type_map[hn] = PayItemType.find_or_create_by!(name: hn).id
    end

    (2..sheet.last_row).each do |r|
      row = sheet.row(r)
      next if row.compact.empty?

      code = idx_code ? row[idx_code].to_s.strip : nil
      name = idx_name ? row[idx_name].to_s.strip : nil
      dept = idx_dept ? row[idx_dept].to_s.strip : nil

      hire_raw = idx_hire ? row[idx_hire] : nil
      hire_date = begin
        hire_raw.is_a?(Date) ? hire_raw : (hire_raw.to_s.strip.empty? ? nil : Date.parse(hire_raw.to_s))
      rescue
        nil
      end

      # 社員の特定：社員番号 > 氏名+所属
      emp = nil
      if code && !code.empty?
        emp = Employee.where(code: code).first_or_initialize
        emp.name ||= name if name && !name.empty?
        emp.index_department ||= dept if dept && !dept.empty?
      else
        emp = Employee.where(name: name, index_department: dept).first_or_initialize
      end
      emp.hire_date ||= hire_date
      emp.save! if emp.changed?

      payroll = Payroll.where(employee_id: emp.id, period_month: period).first_or_create!

      entries = []
      pay_headers.each_with_index do |hn, i|
        val = row[idx_start + i]
        amount = case val
                 when NilClass then 0
                 when Numeric  then val.to_i
                 else val.to_s.gsub(/[,\s]/, "").to_i
                 end
        next if amount == 0
        entries << { payroll_id: payroll.id, pay_item_type_id: type_map[hn], amount: amount }
      end

      PayrollEntry.where(payroll_id: payroll.id).delete_all
      PayrollEntry.insert_all(entries) unless entries.empty?
      puts "Imported #{emp.code || '-'} #{emp.name} (#{emp.index_department})"
    end

    puts "Done: period=#{period}"
  end
end
