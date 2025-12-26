# frozen_string_literal: true

class CreateConversations < ActiveRecord::Migration[7.1]
  def change
    create_table :conversations do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title
      t.text :system_prompt
      t.text :active_system_prompt
      t.json :meta_config
      t.string :status
      t.integer :token_count

      t.timestamps
    end
  end
end
