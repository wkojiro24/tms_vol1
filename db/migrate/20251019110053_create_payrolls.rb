class CreatePayrolls < ActiveRecord::Migration[7.2]
  def change
    create_table :payrolls do |t|
      t.references :employee, null: false, foreign_key: true
      t.string :period_month

      t.timestamps
    end
  end
end
