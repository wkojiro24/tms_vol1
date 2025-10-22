class PayItemType < ApplicationRecord
  has_many :payroll_entries, dependent: :destroy
  has_many :payrolls, through: :payroll_entries
end
