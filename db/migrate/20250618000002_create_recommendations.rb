# frozen_string_literal: true

class CreateRecommendations < ActiveRecord::Migration[8.0]
  def change
    create_table :recommendations do |t|
      t.references :analysis_report, null: false, foreign_key: true
      t.string :category, null: false
      t.string :priority, null: false, default: "medium"
      t.string :title, null: false
      t.text :description, null: false
      t.text :rationale
      t.string :entity_type
      t.string :entity_id
      t.string :entity_name
      t.json :metrics, null: false, default: {}
      t.json :suggested_actions, null: false, default: []
      t.string :status, null: false, default: "open"

      t.timestamps
    end

    add_index :recommendations, :category
    add_index :recommendations, :priority
    add_index :recommendations, :status
  end
end
