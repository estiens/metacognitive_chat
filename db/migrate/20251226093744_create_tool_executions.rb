# frozen_string_literal: true

class CreateToolExecutions < ActiveRecord::Migration[7.1]
  def change
    create_table :tool_executions do |t|
      t.references :conversation, null: false, foreign_key: true
      t.references :tool_definition, null: false, foreign_key: true
      t.text :request
      t.json :parameters
      t.json :result
      t.string :status
      t.text :error_message
      t.datetime :started_at
      t.datetime :completed_at

      t.timestamps
    end
  end
end
