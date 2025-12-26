# frozen_string_literal: true

# ConversationError - Tracks errors that occur during conversation
#
# Used by Error Handler to decide on retry, fallback, or escalation.
#
class ConversationError < ApplicationRecord
  belongs_to :conversation

  # Sources of errors
  SOURCES = %w[
    actor
    director
    adjunct
    tool_coordinator
    circuit_breaker
    api
    unknown
  ].freeze

  # Error types
  ERROR_TYPES = %w[
    api_error
    timeout
    rate_limit
    invalid_response
    parse_error
    tool_failure
    validation_error
    unknown
  ].freeze

  validates :source, inclusion: { in: SOURCES }
  validates :error_type, inclusion: { in: ERROR_TYPES }

  scope :recent, -> { order(created_at: :desc) }
  scope :unhandled, -> { where(handled: false) }
  scope :for_source, ->(src) { where(source: src) }

  def mark_handled!(resolution)
    update!(handled: true, resolution: resolution)
  end
end
