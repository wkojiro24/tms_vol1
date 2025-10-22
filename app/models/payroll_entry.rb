class PayrollEntry < ApplicationRecord
  belongs_to :payroll
  belongs_to :pay_item_type
end
