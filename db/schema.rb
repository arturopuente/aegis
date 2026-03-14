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

ActiveRecord::Schema[8.1].define(version: 2026_03_14_040000) do
  create_table "chain_steps", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "position", null: false
    t.integer "query_id"
    t.integer "scratch_chain_id", null: false
    t.text "sql", null: false
    t.string "status", default: "draft"
    t.datetime "updated_at", null: false
    t.index ["query_id"], name: "index_chain_steps_on_query_id"
    t.index ["scratch_chain_id", "position"], name: "index_chain_steps_on_scratch_chain_id_and_position", unique: true
    t.index ["scratch_chain_id"], name: "index_chain_steps_on_scratch_chain_id"
  end

  create_table "explain_plans", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.json "parsed_nodes"
    t.integer "query_id", null: false
    t.text "raw_plan", null: false
    t.datetime "updated_at", null: false
    t.index ["query_id"], name: "index_explain_plans_on_query_id"
  end

  create_table "pinned_tables", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "database", null: false
    t.integer "position"
    t.string "region"
    t.string "table_name", null: false
    t.datetime "updated_at", null: false
    t.index ["database", "table_name"], name: "index_pinned_tables_on_database_and_table_name", unique: true
  end

  create_table "queries", force: :cascade do |t|
    t.string "athena_query_id"
    t.string "auto_summary"
    t.bigint "bytes_scanned"
    t.string "chain_id"
    t.integer "chain_position"
    t.datetime "created_at", null: false
    t.string "database"
    t.text "error_message"
    t.bigint "execution_time_ms"
    t.text "explain_plan"
    t.string "output_location"
    t.boolean "result_reused", default: false
    t.text "sql", null: false
    t.string "status"
    t.datetime "updated_at", null: false
    t.string "workgroup"
    t.index ["athena_query_id"], name: "index_queries_on_athena_query_id", unique: true
    t.index ["created_at"], name: "index_queries_on_created_at"
    t.index ["status"], name: "index_queries_on_status"
  end

  create_table "saved_queries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "database"
    t.string "name", null: false
    t.json "parameters", default: []
    t.text "sql", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_saved_queries_on_name", unique: true
  end

  create_table "scratch_chains", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "database"
    t.integer "fork_position"
    t.string "name"
    t.integer "parent_chain_id"
    t.datetime "updated_at", null: false
    t.string "workgroup"
  end

  add_foreign_key "chain_steps", "queries"
  add_foreign_key "chain_steps", "scratch_chains"
  add_foreign_key "explain_plans", "queries"
end
