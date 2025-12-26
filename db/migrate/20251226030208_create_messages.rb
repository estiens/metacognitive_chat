# frozen_string_literal: true

class CreateMessages < ActiveRecord::Migration[7.1]
  def change
    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :role
      t.text :content
      t.json :metadata
      t.text :compressed_content
      t.boolean :highlighted
      t.integer :token_count

      t.timestamps
    end
  end
end
