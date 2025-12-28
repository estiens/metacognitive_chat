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

ActiveRecord::Schema[8.1].define(version: 2025_12_28_191803) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "adjunct_outputs", force: :cascade do |t|
    t.bigint "adjunct_id", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.json "output"
    t.integer "triggered_at_turn"
    t.datetime "updated_at", null: false
    t.index ["adjunct_id"], name: "index_adjunct_outputs_on_adjunct_id"
    t.index ["conversation_id"], name: "index_adjunct_outputs_on_conversation_id"
  end

  create_table "adjuncts", force: :cascade do |t|
    t.string "adjunct_type"
    t.string "behavior_mode"
    t.json "config"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.boolean "enabled"
    t.string "model_id"
    t.string "name"
    t.json "output_schema"
    t.text "prompt"
    t.integer "trigger_interval"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_adjuncts_on_conversation_id"
  end

  create_table "agent_interactions", force: :cascade do |t|
    t.boolean "applied", default: false
    t.datetime "applied_at"
    t.text "content"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.bigint "from_agent_id", null: false
    t.integer "interaction_type", default: 0
    t.json "metadata", default: {}
    t.bigint "to_agent_id", null: false
    t.bigint "tool_run_id"
    t.bigint "triggered_by_message_id"
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "created_at"], name: "index_agent_interactions_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_agent_interactions_on_conversation_id"
    t.index ["from_agent_id"], name: "index_agent_interactions_on_from_agent_id"
    t.index ["interaction_type"], name: "index_agent_interactions_on_interaction_type"
    t.index ["to_agent_id"], name: "index_agent_interactions_on_to_agent_id"
    t.index ["tool_run_id"], name: "index_agent_interactions_on_tool_run_id"
    t.index ["triggered_by_message_id"], name: "index_agent_interactions_on_triggered_by_message_id"
  end

  create_table "agents", force: :cascade do |t|
    t.text "active_system_prompt"
    t.json "available_tools", default: []
    t.text "base_system_prompt"
    t.json "config", default: {}
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.boolean "enabled", default: true
    t.string "model_id", null: false
    t.string "name", null: false
    t.integer "priority", default: 0
    t.integer "role", default: 0
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "name"], name: "index_agents_on_conversation_id_and_name", unique: true
    t.index ["conversation_id", "role"], name: "index_agents_on_conversation_id_and_role"
    t.index ["conversation_id"], name: "index_agents_on_conversation_id"
  end

  create_table "circuit_breakers", force: :cascade do |t|
    t.json "config"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "human_approved_at"
    t.string "human_approved_by"
    t.json "metadata"
    t.text "reason"
    t.boolean "requires_human"
    t.string "status"
    t.string "triggered_by"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_circuit_breakers_on_conversation_id"
  end

  create_table "context_snapshots", force: :cascade do |t|
    t.datetime "completed_at"
    t.text "compressed_context"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "heartbeat_at"
    t.json "key_points"
    t.integer "status", default: 0
    t.integer "token_count"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_context_snapshots_on_conversation_id"
  end

  create_table "conversation_errors", force: :cascade do |t|
    t.json "context"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.text "error_message"
    t.string "error_type"
    t.boolean "handled"
    t.string "resolution"
    t.string "source"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_conversation_errors_on_conversation_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.text "active_system_prompt"
    t.string "conversation_type", default: "director", null: false
    t.datetime "created_at", null: false
    t.json "meta_config"
    t.json "settings", default: {}
    t.string "status"
    t.text "system_prompt"
    t.string "title"
    t.integer "token_count"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_type"], name: "index_conversations_on_conversation_type"
    t.index ["user_id"], name: "index_conversations_on_user_id"
  end

  create_table "llm_configs", force: :cascade do |t|
    t.json "capabilities"
    t.decimal "cost_per_token"
    t.datetime "created_at", null: false
    t.json "default_params"
    t.integer "max_tokens"
    t.string "model_id"
    t.string "name"
    t.string "provider"
    t.datetime "updated_at", null: false
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "agent_id"
    t.text "compressed_content"
    t.text "content"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.boolean "highlighted"
    t.json "metadata"
    t.string "role"
    t.integer "token_count"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_messages_on_agent_id"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
  end

  create_table "meta_analyses", force: :cascade do |t|
    t.string "analysis_type"
    t.boolean "applied"
    t.datetime "created_at", null: false
    t.bigint "message_id", null: false
    t.bigint "meta_loop_id", null: false
    t.json "result"
    t.text "suggested_action"
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_meta_analyses_on_message_id"
    t.index ["meta_loop_id"], name: "index_meta_analyses_on_meta_loop_id"
  end

  create_table "meta_loops", force: :cascade do |t|
    t.json "config"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.boolean "enabled"
    t.integer "interval_messages"
    t.datetime "last_run_at"
    t.string "loop_type"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_meta_loops_on_conversation_id"
  end

  create_table "multi_perspective_queries", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.bigint "original_message_id", null: false
    t.text "query_text"
    t.string "status"
    t.text "synthesis"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_multi_perspective_queries_on_conversation_id"
    t.index ["original_message_id"], name: "index_multi_perspective_queries_on_original_message_id"
  end

  create_table "perspective_responses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "llm_config_id", null: false
    t.json "metadata"
    t.bigint "multi_perspective_query_id", null: false
    t.text "response_text"
    t.datetime "updated_at", null: false
    t.index ["llm_config_id"], name: "index_perspective_responses_on_llm_config_id"
    t.index ["multi_perspective_query_id"], name: "index_perspective_responses_on_multi_perspective_query_id"
  end

  create_table "prompt_versions", force: :cascade do |t|
    t.bigint "agent_id", null: false
    t.text "change_reason"
    t.bigint "changed_by_agent_id"
    t.datetime "created_at", null: false
    t.json "metadata", default: {}
    t.text "prompt_text", null: false
    t.bigint "tool_run_id"
    t.datetime "updated_at", null: false
    t.integer "version", null: false
    t.index ["agent_id", "version"], name: "index_prompt_versions_on_agent_id_and_version", unique: true
    t.index ["agent_id"], name: "index_prompt_versions_on_agent_id"
    t.index ["changed_by_agent_id"], name: "index_prompt_versions_on_changed_by_agent_id"
    t.index ["tool_run_id"], name: "index_prompt_versions_on_tool_run_id"
  end

  create_table "tool_definitions", force: :cascade do |t|
    t.integer "category", default: 0
    t.datetime "created_at", null: false
    t.text "description"
    t.boolean "enabled", default: true
    t.string "handler_class"
    t.boolean "is_system", default: false
    t.string "name", null: false
    t.json "parameters_schema", null: false
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_tool_definitions_on_category"
    t.index ["name"], name: "index_tool_definitions_on_name", unique: true
  end

  create_table "tool_executions", force: :cascade do |t|
    t.datetime "completed_at"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.text "error_message"
    t.json "parameters"
    t.text "request"
    t.json "result"
    t.datetime "started_at"
    t.string "status"
    t.bigint "tool_definition_id", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_tool_executions_on_conversation_id"
    t.index ["tool_definition_id"], name: "index_tool_executions_on_tool_definition_id"
  end

  create_table "tool_runs", force: :cascade do |t|
    t.bigint "agent_id", null: false
    t.string "call_id"
    t.datetime "completed_at"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.integer "duration_ms"
    t.text "error"
    t.json "input", default: {}
    t.json "output", default: {}
    t.datetime "started_at"
    t.integer "status", default: 0
    t.bigint "tool_definition_id", null: false
    t.bigint "triggered_by_message_id"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_tool_runs_on_agent_id"
    t.index ["call_id"], name: "index_tool_runs_on_call_id"
    t.index ["conversation_id", "created_at"], name: "index_tool_runs_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_tool_runs_on_conversation_id"
    t.index ["status"], name: "index_tool_runs_on_status"
    t.index ["tool_definition_id"], name: "index_tool_runs_on_tool_definition_id"
    t.index ["triggered_by_message_id"], name: "index_tool_runs_on_triggered_by_message_id"
  end

  create_table "usage_logs", force: :cascade do |t|
    t.integer "completion_tokens"
    t.bigint "conversation_id", null: false
    t.decimal "cost"
    t.datetime "created_at", null: false
    t.json "metadata"
    t.string "model_id"
    t.string "operation"
    t.integer "prompt_tokens"
    t.integer "response_time_ms"
    t.integer "total_tokens"
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_usage_logs_on_conversation_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email"
    t.string "encrypted_password", default: "", null: false
    t.string "name"
    t.json "preferences"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "role", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "adjunct_outputs", "adjuncts"
  add_foreign_key "adjunct_outputs", "conversations"
  add_foreign_key "adjuncts", "conversations"
  add_foreign_key "agent_interactions", "agents", column: "from_agent_id"
  add_foreign_key "agent_interactions", "agents", column: "to_agent_id"
  add_foreign_key "agent_interactions", "conversations"
  add_foreign_key "agent_interactions", "messages", column: "triggered_by_message_id"
  add_foreign_key "agent_interactions", "tool_runs"
  add_foreign_key "agents", "conversations"
  add_foreign_key "circuit_breakers", "conversations"
  add_foreign_key "context_snapshots", "conversations"
  add_foreign_key "conversation_errors", "conversations"
  add_foreign_key "conversations", "users"
  add_foreign_key "messages", "agents"
  add_foreign_key "messages", "conversations"
  add_foreign_key "meta_analyses", "messages"
  add_foreign_key "meta_analyses", "meta_loops"
  add_foreign_key "meta_loops", "conversations"
  add_foreign_key "multi_perspective_queries", "conversations"
  add_foreign_key "multi_perspective_queries", "messages", column: "original_message_id"
  add_foreign_key "perspective_responses", "llm_configs"
  add_foreign_key "perspective_responses", "multi_perspective_queries"
  add_foreign_key "prompt_versions", "agents"
  add_foreign_key "prompt_versions", "agents", column: "changed_by_agent_id"
  add_foreign_key "prompt_versions", "tool_runs"
  add_foreign_key "tool_executions", "conversations"
  add_foreign_key "tool_executions", "tool_definitions"
  add_foreign_key "tool_runs", "agents"
  add_foreign_key "tool_runs", "conversations"
  add_foreign_key "tool_runs", "messages", column: "triggered_by_message_id"
  add_foreign_key "tool_runs", "tool_definitions"
  add_foreign_key "usage_logs", "conversations"
end
