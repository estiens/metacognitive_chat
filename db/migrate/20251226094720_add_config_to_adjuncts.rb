# frozen_string_literal: true

class AddConfigToAdjuncts < ActiveRecord::Migration[7.1]
  def change
    add_column :adjuncts, :config, :json
  end
end
