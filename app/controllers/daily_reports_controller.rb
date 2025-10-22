class DailyReportsController < ApplicationController
  before_action :set_daily_report, only: %i[ show edit update destroy ]

  def index
    @daily_reports = DailyReport.order(created_at: :desc)
  end

  def show; end

  def new
    @daily_report = DailyReport.new
  end

  def edit; end

  def create
    @daily_report = DailyReport.new(daily_report_params)
    if @daily_report.save
      redirect_to daily_reports_url, notice: "Daily report was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @daily_report.update(daily_report_params)
      redirect_to daily_reports_url, notice: "Daily report was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @daily_report.destroy!
    redirect_to daily_reports_url, notice: "Daily report was successfully destroyed."
  end

  private
    def set_daily_report
      @daily_report = DailyReport.find(params[:id])
    end

    def daily_report_params
      params.require(:daily_report).permit(:date, :driver_name, :km, :cargo, :night)
    end
end
