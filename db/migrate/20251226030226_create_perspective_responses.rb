# frozen_string_literal: true

class CreatePerspectiveResponses < ActiveRecord::Migration[7.1]
  def change
    create_table :perspective_responses do |t|
      t.references :multi_perspective_query, null: false, foreign_key: true
      t.references :llm_config, null: false, foreign_key: true
      t.text :response_text
      t.json :metadata

      t.timestamps
    end
  end
end
