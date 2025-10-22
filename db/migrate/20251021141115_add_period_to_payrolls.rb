class AddPeriodToPayrolls < ActiveRecord::Migration[7.2]
  def change
    # 取込は「月次」単位なので Date 型で その月の1日 を入れる前提
    add_column :payrolls, :period, :date, null: false

    # 社員 × 月 でユニークにする（重複登録防止）
    add_index :payrolls, [:employee_id, :period], unique: true
  end
end
