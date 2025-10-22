class Employee < ApplicationRecord
  has_many :evaluations, dependent: :destroy
  has_many :payrolls, dependent: :destroy

  validates :name, presence: true
  validates :code, uniqueness: true, allow_nil: true, allow_blank: true
end
