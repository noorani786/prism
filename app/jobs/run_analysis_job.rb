# frozen_string_literal: true

class RunAnalysisJob < ApplicationJob
  queue_as :default

  def perform(analysis_report_id)
    report = AnalysisReport.find(analysis_report_id)
    Prism::Engine::Orchestrator.new(
      customer_id: report.customer_id,
      lookback_days: report.lookback_days
    ).run!(report: report)
  end
end
