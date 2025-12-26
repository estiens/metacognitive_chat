# frozen_string_literal: true

class AddAgentToMessages < ActiveRecord::Migration[7.1]
  def change
    add_reference :messages, :agent, null: true, foreign_key: true
  end
end
