# frozen_string_literal: true

class AnalysisReportsController < ApplicationController
  def index
    @reports = AnalysisReport.recent.limit(20)
  end

  def show
    @report = AnalysisReport.find(params[:id])
    @recommendations = @report.recommendations.by_priority
  end

  def new
    @report = AnalysisReport.new(
      customer_id: Rails.application.config.prism.dig("google_ads", "customer_id"),
      lookback_days: Rails.application.config.prism["lookback_days"]
    )
  end

  def create
    @report = AnalysisReport.create!(
      customer_id: params[:customer_id].presence || Rails.application.config.prism.dig("google_ads", "customer_id"),
      lookback_days: params[:lookback_days].presence || Rails.application.config.prism["lookback_days"]
    )

    RunAnalysisJob.perform_later(@report.id)

    redirect_to @report, notice: "Analysis started. Results will appear shortly."
  end
end
