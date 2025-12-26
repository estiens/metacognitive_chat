# frozen_string_literal: true

class CreateToolRuns < ActiveRecord::Migration[7.1]
  def change
    create_table :tool_runs do |t|
      t.references :agent, null: false, foreign_key: true
      t.references :tool_definition, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.references :triggered_by_message, foreign_key: { to_table: :messages }
      t.string :call_id
      t.json :input, default: {}
      t.json :output, default: {}
      t.integer :status, default: 0
      t.text :error
      t.datetime :started_at
      t.datetime :completed_at
      t.integer :duration_ms

      t.timestamps
    end

    add_index :tool_runs, :call_id
    add_index :tool_runs, :status
    add_index :tool_runs, %i[conversation_id created_at]
  end
end
