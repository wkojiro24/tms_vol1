class EmployeesController < ApplicationController
  def index
    @employees = Employee.order(:id)
  end

  def show
    @employee = Employee.find(params[:id])

    # すべての給与項目を安定順（作成順=ID順）で並べる
    @item_types = PayItemType.order(:id)

    # 月次給与＋その内訳を一度に取得
    @payrolls = @employee.payrolls
                         .includes(payroll_entries: :pay_item_type)
                         .order(:period_month)

    # 行ごとに「pay_item_type_id => 金額」のハッシュを持たせる
    @rows = @payrolls.map do |p|
      amounts = Hash.new(0)
      p.payroll_entries.each do |e|
        amounts[e.pay_item_type_id] += e.amount.to_i
      end
      { period: p.period_month, amounts: amounts }
    end
  end
end
