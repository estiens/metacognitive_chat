class AddConversationTypeToConversations < ActiveRecord::Migration[8.1]
  def change
    add_column :conversations, :conversation_type, :string, default: 'director', null: false
    add_index :conversations, :conversation_type
  end
end
