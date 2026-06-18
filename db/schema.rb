# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2025_06_18_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "analysis_reports", force: :cascade do |t|
    t.string "status", default: "pending", null: false
    t.string "customer_id", null: false
    t.integer "lookback_days", default: 30, null: false
    t.json "campaign_data", default: {}, null: false
    t.json "landing_page_data", default: {}, null: false
    t.json "competitive_data", default: {}, null: false
    t.json "company_data", default: {}, null: false
    t.json "hubspot_data", default: {}, null: false
    t.json "summary", default: {}, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_analysis_reports_on_created_at"
    t.index ["customer_id"], name: "index_analysis_reports_on_customer_id"
    t.index ["status"], name: "index_analysis_reports_on_status"
  end

  create_table "recommendations", force: :cascade do |t|
    t.integer "analysis_report_id", null: false
    t.string "category", null: false
    t.string "priority", default: "medium", null: false
    t.string "title", null: false
    t.text "description", null: false
    t.text "rationale"
    t.string "entity_type"
    t.string "entity_id"
    t.string "entity_name"
    t.json "metrics", default: {}, null: false
    t.json "suggested_actions", default: [], null: false
    t.string "status", default: "open", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["analysis_report_id"], name: "index_recommendations_on_analysis_report_id"
    t.index ["category"], name: "index_recommendations_on_category"
    t.index ["priority"], name: "index_recommendations_on_priority"
    t.index ["status"], name: "index_recommendations_on_status"
  end

  add_foreign_key "recommendations", "analysis_reports"
end
