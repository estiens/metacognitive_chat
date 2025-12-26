# frozen_string_literal: true

class ToolRun < ApplicationRecord
  belongs_to :agent
  belongs_to :tool_definition
  belongs_to :conversation
  belongs_to :triggered_by_message, class_name: 'Message', optional: true
  has_one :agent_interaction, dependent: :nullify

  enum :status, { pending: 0, running: 1, completed: 2, failed: 3 }

  validates :status, presence: true

  scope :recent, -> { order(created_at: :desc) }
  scope :successful, -> { where(status: :completed) }
  scope :failed, -> { where(status: :failed) }

  # Execute the tool
  def execute!
    return if completed? || failed?

    update!(status: :running, started_at: Time.current)

    handler = tool_definition.handler_class.constantize.new(self)
    handler.execute
  rescue StandardError => e
    update!(
      status: :failed,
      error: "#{e.class}: #{e.message}",
      completed_at: Time.current
    )
    Rails.logger.error("ToolRun ##{id} failed: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
    raise
  end

  # Mark as successful
  def succeed!(output_data)
    update!(
      status: :completed,
      output: output_data,
      completed_at: Time.current,
      duration_ms: calculate_duration
    )
  end

  # Mark as failed
  def fail!(error_message)
    update!(
      status: :failed,
      error: error_message,
      completed_at: Time.current,
      duration_ms: calculate_duration
    )
  end

  private

  def calculate_duration
    return nil unless started_at

    ((Time.current - started_at) * 1000).to_i
  end
end
