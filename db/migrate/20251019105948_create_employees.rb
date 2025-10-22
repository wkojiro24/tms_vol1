class CreateEmployees < ActiveRecord::Migration[7.2]
  def change
    create_table :employees do |t|
      t.string :name
      t.string :department
      t.date :hired_on
      t.string :code

      t.timestamps
    end
  end
end
