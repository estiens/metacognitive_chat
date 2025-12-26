# frozen_string_literal: true

class CreateToolDefinitions < ActiveRecord::Migration[7.1]
  def change
    create_table :tool_definitions do |t|
      t.string :name, null: false
      t.text :description
      t.json :parameters_schema, null: false
      t.string :handler_class
      t.integer :category, default: 0
      t.boolean :is_system, default: false
      t.boolean :enabled, default: true

      t.timestamps
    end

    add_index :tool_definitions, :name, unique: true
    add_index :tool_definitions, :category
  end
end
