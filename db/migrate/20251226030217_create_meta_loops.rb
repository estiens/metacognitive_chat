# frozen_string_literal: true

class CreateMetaLoops < ActiveRecord::Migration[7.1]
  def change
    create_table :meta_loops do |t|
      t.references :conversation, null: false, foreign_key: true
      t.string :loop_type
      t.json :config
      t.integer :interval_messages
      t.datetime :last_run_at
      t.boolean :enabled

      t.timestamps
    end
  end
end
