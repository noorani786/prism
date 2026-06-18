# frozen_string_literal: true

class AnalysisReport < ApplicationRecord
  STATUSES = %w[pending running completed failed].freeze

  has_many :recommendations, dependent: :destroy

  validates :status, inclusion: { in: STATUSES }
  validates :customer_id, presence: true

  scope :recent, -> { order(created_at: :desc) }
  scope :completed, -> { where(status: "completed") }

  def running!
    update!(status: "running", started_at: Time.current)
  end

  def complete!(summary:)
    update!(
      status: "completed",
      summary: summary,
      completed_at: Time.current
    )
  end

  def fail!(message)
    update!(
      status: "failed",
      error_message: message,
      completed_at: Time.current
    )
  end

  def high_priority_recommendations
    recommendations.where(priority: %w[critical high]).order(:priority)
  end

  STATUSES.each do |status_name|
    define_method(:"#{status_name}?") { status == status_name }
  end
end
