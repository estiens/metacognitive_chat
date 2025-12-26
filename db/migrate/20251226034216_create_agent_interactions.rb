# frozen_string_literal: true

class CreateAgentInteractions < ActiveRecord::Migration[7.1]
  def change
    create_table :agent_interactions do |t|
      t.references :conversation, null: false, foreign_key: true
      t.references :from_agent, null: false, foreign_key: { to_table: :agents }
      t.references :to_agent, null: false, foreign_key: { to_table: :agents }
      t.references :triggered_by_message, foreign_key: { to_table: :messages }
      t.references :tool_run, foreign_key: true
      t.integer :interaction_type, default: 0
      t.text :content
      t.json :metadata, default: {}
      t.boolean :applied, default: false
      t.datetime :applied_at

      t.timestamps
    end

    add_index :agent_interactions, %i[conversation_id created_at]
    add_index :agent_interactions, :interaction_type
  end
end
