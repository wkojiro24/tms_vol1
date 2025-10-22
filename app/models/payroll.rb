class Payroll < ApplicationRecord
  belongs_to :employee
  validates :period, presence: true
  validates :employee_id, uniqueness: { scope: :period } # 社員×月で一意
  has_many :payroll_entries, dependent: :destroy
  has_many :pay_item_types, through: :payroll_entries

end
