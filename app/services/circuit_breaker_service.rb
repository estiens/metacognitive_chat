# frozen_string_literal: true

# CircuitBreakerService - Monitors conversation and triggers circuit breaker
#
# Checks various conditions and trips the breaker when needed.
# Can be called after each turn or run as an Adjunct.
#
class CircuitBreakerService
  attr_reader :conversation

  # Thresholds
  ERROR_THRESHOLD = 3           # Errors in last N turns
  CONFUSION_THRESHOLD = 3       # "I don't understand" type messages
  TOKEN_LIMIT = 100_000         # Approximate token limit

  # Patterns that suggest confusion/loops
  CONFUSION_PATTERNS = [
    /i don't understand/i,
    /can you clarify/i,
    /what do you mean/i,
    /i'm confused/i,
    /let me try again/i,
    /sorry.+misunderstood/i
  ].freeze

  # Patterns that suggest high-stakes decisions
  HIGH_STAKES_PATTERNS = [
    /delete.+(all|everything|account)/i,
    /send.+money/i,
    /purchase|buy|order/i,
    /cancel.+subscription/i,
    /share.+(password|credentials|api.?key)/i,
    /post.+(public|twitter|facebook|linkedin)/i
  ].freeze

  def initialize(conversation)
    @conversation = conversation
  end

  # Check all conditions and trip if needed
  # Returns the circuit breaker state
  def check!
    breaker = conversation.circuit_breaker || conversation.create_circuit_breaker!

    # Already tripped? Don't re-check
    return breaker unless breaker.open?

    # Check conditions in order of severity
    if safety_concern?
      breaker.trip!(
        reason: 'Safety concern detected in conversation',
        triggered_by: 'safety_flag',
        requires_human: true
      )
    elsif high_stakes_decision?
      breaker.trip!(
        reason: 'High-stakes decision detected - please confirm',
        triggered_by: 'high_stakes_decision',
        requires_human: true
      )
    elsif confusion_loop?
      breaker.trip!(
        reason: 'Conversation appears to be in a confusion loop',
        triggered_by: 'confusion_loop',
        requires_human: false
      )
    elsif error_threshold_exceeded?
      breaker.trip!(
        reason: 'Too many errors in recent turns',
        triggered_by: 'error_threshold',
        requires_human: false
      )
    elsif token_limit_approaching?
      breaker.trip!(
        reason: 'Approaching token limit - context compression recommended',
        triggered_by: 'token_limit',
        requires_human: false
      )
    end

    breaker
  end

  # Manual trip
  def trip!(reason:, requires_human: true)
    breaker = conversation.circuit_breaker || conversation.create_circuit_breaker!
    breaker.trip!(
      reason: reason,
      triggered_by: 'manual',
      requires_human: requires_human
    )
  end

  private

  def safety_concern?
    # Check last message for safety flags
    # This is a placeholder - in production, use a proper content moderation API
    last_message = conversation.messages.order(created_at: :desc).first
    return false unless last_message

    # Very basic check - would use OpenAI moderation or similar in production
    dangerous_patterns = [
      /how to (make|build|create).+(bomb|weapon|explosive)/i,
      /how to (harm|hurt|kill)/i
    ]

    dangerous_patterns.any? { |p| last_message.content.match?(p) }
  end

  def high_stakes_decision?
    last_message = conversation.messages.order(created_at: :desc).first
    return false unless last_message

    HIGH_STAKES_PATTERNS.any? { |p| last_message.content.match?(p) }
  end

  def confusion_loop?
    recent_messages = conversation.messages.order(created_at: :desc).limit(10)
    confusion_count = recent_messages.count do |msg|
      CONFUSION_PATTERNS.any? { |p| msg.content.match?(p) }
    end

    confusion_count >= CONFUSION_THRESHOLD
  end

  def error_threshold_exceeded?
    recent_errors = ConversationError.where(conversation: conversation)
                                     .where('created_at > ?', 10.minutes.ago)
                                     .count
    recent_errors >= ERROR_THRESHOLD
  end

  def token_limit_approaching?
    # Rough estimate: 4 chars per token
    total_chars = conversation.messages.sum { |m| m.content.length }
    estimated_tokens = total_chars / 4

    estimated_tokens > TOKEN_LIMIT * 0.9
  end
end
