# frozen_string_literal: true

# CircuitBreaker - Controls conversation flow for safety and human-in-the-loop
#
# Can pause, require approval, or terminate conversations based on triggers.
# Implements human-in-the-loop pattern for high-stakes decisions.
#
# Statuses:
#   - open: Conversation flows normally
#   - tripped: Conversation paused, awaiting action
#   - pending_human: Requires human approval to continue
#   - closed: Conversation terminated
#
class CircuitBreaker < ApplicationRecord
  include Primitive

  belongs_to :conversation

  # Primitive interface
  def primitive_type
    :circuit_breaker
  end

  enum :status, {
    open: 'open',
    tripped: 'tripped',
    pending_human: 'pending_human',
    closed: 'closed'
  }, default: :open

  # What triggered the breaker
  TRIGGERS = %w[
    safety_flag
    confusion_loop
    high_stakes_decision
    explicit_request
    error_threshold
    token_limit
    time_limit
    manual
  ].freeze

  validates :triggered_by, inclusion: { in: TRIGGERS }, allow_nil: true

  scope :active, -> { where.not(status: :open) }
  scope :requiring_human, -> { where(status: :pending_human) }

  # Trip the breaker
  def trip!(reason:, triggered_by:, requires_human: false)
    update!(
      status: requires_human ? :pending_human : :tripped,
      reason: reason,
      triggered_by: triggered_by,
      requires_human: requires_human
    )
  end

  # Human approves continuation
  def approve!(by:)
    update!(
      status: :open,
      human_approved_at: Time.current,
      human_approved_by: by
    )
  end

  # Human rejects / closes conversation
  def reject!(by:, reason: nil)
    update!(
      status: :closed,
      human_approved_at: Time.current,
      human_approved_by: by,
      reason: reason || self.reason
    )
  end

  # Reset to open state
  def reset!
    update!(status: :open, reason: nil, triggered_by: nil)
  end

  # Check if conversation can proceed
  def allows_continuation?
    open?
  end

  # Check if human action is needed
  def needs_human?
    pending_human?
  end
end
