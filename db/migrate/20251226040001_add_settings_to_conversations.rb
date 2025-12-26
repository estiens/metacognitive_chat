# frozen_string_literal: true

class AddSettingsToConversations < ActiveRecord::Migration[7.1]
  def change
    add_column :conversations, :settings, :json, default: {}
  end
end
