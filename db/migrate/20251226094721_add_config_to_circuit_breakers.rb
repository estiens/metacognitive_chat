# frozen_string_literal: true

class AddConfigToCircuitBreakers < ActiveRecord::Migration[7.1]
  def change
    add_column :circuit_breakers, :config, :json
  end
end
