# frozen_string_literal: true

class CreateMetaAnalyses < ActiveRecord::Migration[7.1]
  def change
    create_table :meta_analyses do |t|
      t.references :message, null: false, foreign_key: true
      t.references :meta_loop, null: false, foreign_key: true
      t.string :analysis_type
      t.json :result
      t.text :suggested_action
      t.boolean :applied

      t.timestamps
    end
  end
end
