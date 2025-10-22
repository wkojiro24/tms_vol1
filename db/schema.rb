# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2025_10_21_141115) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "daily_reports", force: :cascade do |t|
    t.date "date"
    t.string "driver_name"
    t.integer "km"
    t.string "cargo"
    t.boolean "night"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "employees", force: :cascade do |t|
    t.string "name"
    t.string "department"
    t.date "hired_on"
    t.string "code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "pay_item_types", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "payroll_entries", force: :cascade do |t|
    t.bigint "payroll_id", null: false
    t.bigint "pay_item_type_id", null: false
    t.integer "amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pay_item_type_id"], name: "index_payroll_entries_on_pay_item_type_id"
    t.index ["payroll_id"], name: "index_payroll_entries_on_payroll_id"
  end

  create_table "payrolls", force: :cascade do |t|
    t.bigint "employee_id", null: false
    t.string "period_month"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "period", null: false
    t.index ["employee_id", "period"], name: "index_payrolls_on_employee_id_and_period", unique: true
    t.index ["employee_id"], name: "index_payrolls_on_employee_id"
  end

  add_foreign_key "payroll_entries", "pay_item_types"
  add_foreign_key "payroll_entries", "payrolls"
  add_foreign_key "payrolls", "employees"
end
