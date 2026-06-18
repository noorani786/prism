# frozen_string_literal: true

class Recommendation < ApplicationRecord
  CATEGORIES = %w[
    budget
    bidding
    keywords
    ad_copy
    landing_page
    targeting
    competitive
    attribution
    structure
  ].freeze

  PRIORITIES = %w[critical high medium low].freeze
  STATUSES = %w[open accepted dismissed implemented].freeze

  belongs_to :analysis_report

  validates :category, inclusion: { in: CATEGORIES }
  validates :priority, inclusion: { in: PRIORITIES }
  validates :status, inclusion: { in: STATUSES }
  validates :title, :description, presence: true

  scope :by_priority, -> { order(Arel.sql("CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END")) }
  scope :open, -> { where(status: "open") }
end
