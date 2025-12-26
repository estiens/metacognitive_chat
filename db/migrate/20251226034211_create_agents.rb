# frozen_string_literal: true

class CreateAgents < ActiveRecord::Migration[7.1]
  def change
    create_table :agents do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :role, default: 0
      t.string :model_id, null: false
      t.text :base_system_prompt
      t.text :active_system_prompt
      t.json :config, default: {}
      t.json :available_tools, default: []
      t.boolean :enabled, default: true
      t.integer :priority, default: 0

      t.timestamps
    end

    add_index :agents, %i[conversation_id name], unique: true
    add_index :agents, %i[conversation_id role]
  end
end
