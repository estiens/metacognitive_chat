# frozen_string_literal: true

class CreateContextSnapshots < ActiveRecord::Migration[7.1]
  def change
    create_table :context_snapshots do |t|
      t.references :conversation, null: false, foreign_key: true
      t.text :compressed_context
      t.json :key_points
      t.integer :token_count

      t.timestamps
    end
  end
end
