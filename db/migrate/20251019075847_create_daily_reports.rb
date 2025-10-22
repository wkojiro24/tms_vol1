class CreateDailyReports < ActiveRecord::Migration[7.2]
  def change
    create_table :daily_reports do |t|
      t.date :date
      t.string :driver_name
      t.integer :km
      t.string :cargo
      t.boolean :night

      t.timestamps
    end
  end
end
