# frozen_string_literal: true

class ContextSnapshot < ApplicationRecord
  belongs_to :conversation

  enum :status, { processing: 0, completed: 1, failed: 2 }

  validates :compressed_context, presence: true, if: :completed?

  scope :recent, -> { order(created_at: :desc) }

  # Alias for convenience
  alias_attribute :content, :compressed_context
  alias_attribute :metadata, :key_points

  # Return the turn number when this snapshot was created
  # Stored in metadata as 'turn_number', or nil if not tracked
  def turn_number
    return nil unless key_points.is_a?(Hash)

    key_points['turn_number']
  end

  # The content contains:
  # - Compressed history from director
  # - Any steering notes
  # - Formatted as a context preamble for the actor

  def mark_completed!(content, metadata = {})
    update!(
      status: :completed,
      compressed_context: content,
      key_points: metadata,
      completed_at: Time.current
    )
  end

  def mark_failed!(error)
    update!(
      status: :failed,
      key_points: (key_points || {}).merge('error' => error, 'failed_at' => Time.current.iso8601),
      completed_at: Time.current
    )
  end

  # Update heartbeat to show job is still alive
  def touch_heartbeat!
    update_column(:heartbeat_at, Time.current)
  end

  # Check if snapshot appears stuck (no heartbeat for threshold)
  def stuck?(threshold: 5.minutes)
    return false unless processing?

    last_activity = heartbeat_at || created_at
    last_activity < threshold.ago
  end

  # Mark as failed due to being stuck
  def mark_stuck!
    mark_failed!("Job timed out - no heartbeat for 5+ minutes")
  end
end
