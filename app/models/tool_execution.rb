# frozen_string_literal: true

# ToolExecution - Record of a tool being executed
#
# Tracks the full lifecycle: request → execution → result
# Used by Tool Coordinator to manage tool calls on Actor's behalf.
#
class ToolExecution < ApplicationRecord
  belongs_to :conversation
  belongs_to :tool_definition

  enum :status, {
    pending: 'pending',
    running: 'running',
    completed: 'completed',
    failed: 'failed',
    timeout: 'timeout'
  }, default: :pending

  scope :recent, -> { order(created_at: :desc) }
  scope :for_conversation, ->(conv) { where(conversation: conv) }

  def duration
    return nil unless started_at && completed_at

    completed_at - started_at
  end

  def mark_running!
    update!(status: :running, started_at: Time.current)
  end

  def mark_completed!(result_data)
    update!(
      status: :completed,
      result: result_data,
      completed_at: Time.current
    )
  end

  def mark_failed!(error)
    update!(
      status: :failed,
      error_message: error,
      completed_at: Time.current
    )
  end
end
