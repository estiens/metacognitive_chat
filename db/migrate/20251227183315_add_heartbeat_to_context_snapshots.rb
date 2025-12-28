class AddHeartbeatToContextSnapshots < ActiveRecord::Migration[8.1]
  def change
    add_column :context_snapshots, :heartbeat_at, :datetime
  end
end
