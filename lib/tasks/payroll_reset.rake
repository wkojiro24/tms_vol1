# frozen_string_literal: true
namespace :payroll do
  desc "給与関連データを全削除（PayrollEntry/Payroll/Employee/PayItemType を空に）"
  task :purge_all => :environment do
    puts "Deleting payroll entries..."
    PayrollEntry.delete_all
    puts "Deleting payrolls..."
    Payroll.delete_all
    puts "Deleting employees..."
    Employee.delete_all
    puts "Deleting pay item types..."
    PayItemType.delete_all
    puts "Done."
  end
end
