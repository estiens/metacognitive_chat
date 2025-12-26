# frozen_string_literal: true

class CreateLlmConfigs < ActiveRecord::Migration[7.1]
  def change
    create_table :llm_configs do |t|
      t.string :name
      t.string :model_id
      t.string :provider
      t.json :capabilities
      t.decimal :cost_per_token
      t.integer :max_tokens
      t.json :default_params

      t.timestamps
    end
  end
end
