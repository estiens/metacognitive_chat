# frozen_string_literal: true

class CreateAdjuncts < ActiveRecord::Migration[7.1]
  def change
    create_table :adjuncts do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :name
      t.string :adjunct_type
      t.text :prompt
      t.json :output_schema
      t.integer :trigger_interval
      t.string :model_id
      t.boolean :enabled

      t.timestamps
    end
  end
end
