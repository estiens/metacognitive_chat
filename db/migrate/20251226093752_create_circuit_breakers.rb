# frozen_string_literal: true

class CreateCircuitBreakers < ActiveRecord::Migration[7.1]
  def change
    create_table :circuit_breakers do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :status
      t.text :reason
      t.string :triggered_by
      t.boolean :requires_human
      t.datetime :human_approved_at
      t.string :human_approved_by
      t.json :metadata

      t.timestamps
    end
  end
end
