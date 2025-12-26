# frozen_string_literal: true

class AddBehaviorModeToAdjuncts < ActiveRecord::Migration[7.1]
  def change
    add_column :adjuncts, :behavior_mode, :string
  end
end
