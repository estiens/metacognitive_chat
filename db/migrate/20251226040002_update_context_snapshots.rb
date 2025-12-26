# frozen_string_literal: true

class UpdateContextSnapshots < ActiveRecord::Migration[7.1]
  def change
    add_column :context_snapshots, :status, :integer, default: 0 unless column_exists?(:context_snapshots, :status)
    return if column_exists?(:context_snapshots, :completed_at)

    add_column :context_snapshots, :completed_at, :datetime
  end
end
