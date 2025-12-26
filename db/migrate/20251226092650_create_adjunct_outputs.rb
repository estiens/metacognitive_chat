# frozen_string_literal: true

class CreateAdjunctOutputs < ActiveRecord::Migration[7.1]
  def change
    create_table :adjunct_outputs do |t|
      t.references :adjunct, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.json :output
      t.integer :triggered_at_turn

      t.timestamps
    end
  end
end
