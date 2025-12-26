# frozen_string_literal: true

class CreatePromptVersions < ActiveRecord::Migration[7.1]
  def change
    create_table :prompt_versions do |t|
      t.references :agent, null: false, foreign_key: true
      t.references :changed_by_agent, foreign_key: { to_table: :agents }
      t.references :tool_run, foreign_key: true
      t.text :prompt_text, null: false
      t.integer :version, null: false
      t.text :change_reason
      t.json :metadata, default: {}

      t.timestamps
    end

    add_index :prompt_versions, %i[agent_id version], unique: true
  end
end
