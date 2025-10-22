class CreatePayItemTypes < ActiveRecord::Migration[7.2]
  def change
    create_table :pay_item_types do |t|
      t.string :name

      t.timestamps
    end
  end
end
