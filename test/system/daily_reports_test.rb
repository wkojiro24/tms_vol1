require "application_system_test_case"

class DailyReportsTest < ApplicationSystemTestCase
  setup do
    @daily_report = daily_reports(:one)
  end

  test "visiting the index" do
    visit daily_reports_url
    assert_selector "h1", text: "Daily reports"
  end

  test "should create daily report" do
    visit daily_reports_url
    click_on "New daily report"

    fill_in "Cargo", with: @daily_report.cargo
    fill_in "Date", with: @daily_report.date
    fill_in "Driver name", with: @daily_report.driver_name
    fill_in "Km", with: @daily_report.km
    check "Night" if @daily_report.night
    click_on "Create Daily report"

    assert_text "Daily report was successfully created"
    click_on "Back"
  end

  test "should update Daily report" do
    visit daily_report_url(@daily_report)
    click_on "Edit this daily report", match: :first

    fill_in "Cargo", with: @daily_report.cargo
    fill_in "Date", with: @daily_report.date
    fill_in "Driver name", with: @daily_report.driver_name
    fill_in "Km", with: @daily_report.km
    check "Night" if @daily_report.night
    click_on "Update Daily report"

    assert_text "Daily report was successfully updated"
    click_on "Back"
  end

  test "should destroy Daily report" do
    visit daily_report_url(@daily_report)
    click_on "Destroy this daily report", match: :first

    assert_text "Daily report was successfully destroyed"
  end
end
