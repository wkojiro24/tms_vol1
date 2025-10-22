# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end
# db/seeds.rb
# db/seeds.rb
# db/seeds.rb
employees = [
  { code: "E001", name: "田中太郎", dept: "東京" },
  { code: "E002", name: "佐藤花子", dept: "東京" },
  { code: "E003", name: "鈴木一郎", dept: "大阪" },
  { code: "E004", name: "高橋美咲", dept: "名古屋" },
  { code: "E005", name: "伊藤健",   dept: "福岡" },
]

employees.each do |row|
  Employee.find_or_create_by!(code: row[:code]) do |e|
    e.name = row[:name]
    # どちらのカラムがあるかに合わせて代入（無い方はスキップ）
    e.department_name = row[:dept] if e.respond_to?(:department_name=)
    e.department      = row[:dept] if e.respond_to?(:department=)
  end
end

puts "Seeded employees: #{Employee.count}"


