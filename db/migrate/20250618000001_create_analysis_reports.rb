# frozen_string_literal: true

class CreateAnalysisReports < ActiveRecord::Migration[8.0]
  def change
    create_table :analysis_reports do |t|
      t.string :status, null: false, default: "pending"
      t.string :customer_id, null: false
      t.integer :lookback_days, null: false, default: 30
      t.json :campaign_data, null: false, default: {}
      t.json :landing_page_data, null: false, default: {}
      t.json :competitive_data, null: false, default: {}
      t.json :company_data, null: false, default: {}
      t.json :hubspot_data, null: false, default: {}
      t.json :summary, null: false, default: {}
      t.text :error_message
      t.datetime :started_at
      t.datetime :completed_at

      t.timestamps
    end

    add_index :analysis_reports, :status
    add_index :analysis_reports, :customer_id
    add_index :analysis_reports, :created_at
  end
end
