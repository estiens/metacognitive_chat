# frozen_string_literal: true

class CreateUsageLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :usage_logs do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :operation
      t.string :model_id
      t.integer :prompt_tokens
      t.integer :completion_tokens
      t.integer :total_tokens
      t.decimal :cost
      t.integer :response_time_ms
      t.json :metadata

      t.timestamps
    end
  end
end
