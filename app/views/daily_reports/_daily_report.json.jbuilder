json.extract! daily_report, :id, :date, :driver_name, :km, :cargo, :night, :created_at, :updated_at
json.url daily_report_url(daily_report, format: :json)
