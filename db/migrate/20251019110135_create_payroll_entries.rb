class CreatePayrollEntries < ActiveRecord::Migration[7.2]
  def change
    create_table :payroll_entries do |t|
      t.references :payroll, null: false, foreign_key: true
      t.references :pay_item_type, null: false, foreign_key: true
      t.integer :amount

      t.timestamps
    end
  end
end
