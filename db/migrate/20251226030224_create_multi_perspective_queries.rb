# frozen_string_literal: true

class CreateMultiPerspectiveQueries < ActiveRecord::Migration[7.1]
  def change
    create_table :multi_perspective_queries do |t|
      t.references :conversation, null: false, foreign_key: true
      t.references :original_message, null: false, foreign_key: { to_table: :messages }
      t.text :query_text
      t.text :synthesis
      t.string :status

      t.timestamps
    end
  end
end
