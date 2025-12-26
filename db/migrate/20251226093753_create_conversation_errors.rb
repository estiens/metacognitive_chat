# frozen_string_literal: true

class CreateConversationErrors < ActiveRecord::Migration[7.1]
  def change
    create_table :conversation_errors do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :source
      t.string :error_type
      t.text :error_message
      t.json :context
      t.boolean :handled
      t.string :resolution

      t.timestamps
    end
  end
end
