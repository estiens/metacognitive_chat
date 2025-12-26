# frozen_string_literal: true

# ErrorHandlerService - Catches and handles errors in the conversation flow
#
# Strategies:
#   - retry: Try the same operation again
#   - fallback: Use a simpler/cheaper model
#   - graceful: Inject an apology message and continue
#   - escalate: Trip circuit breaker for human review
#
class ErrorHandlerService
  attr_reader :conversation

  # Retry limits per error type
  RETRY_LIMITS = {
    'api_error' => 2,
    'timeout' => 1,
    'rate_limit' => 3,
    'invalid_response' => 1,
    'parse_error' => 1,
    'tool_failure' => 1,
    'validation_error' => 0,
    'unknown' => 0
  }.freeze

  # Fallback models (cheaper/more reliable)
  FALLBACK_MODELS = [
    'anthropic/claude-3-haiku',
    'openai/gpt-4o-mini',
    'google/gemini-flash-1.5'
  ].freeze

  def initialize(conversation)
    @conversation = conversation
  end

  # Handle an error and return the resolution strategy
  # Returns: { strategy: :retry/:fallback/:graceful/:escalate, message: "..." }
  def handle(error, source:, context: {})
    # Log the error
    error_record = log_error(error, source, context)

    # Determine strategy based on error type and history
    strategy = determine_strategy(error_record)

    # Execute strategy
    result = execute_strategy(strategy, error_record)

    # Mark as handled
    error_record.mark_handled!(strategy.to_s)

    result
  end

  # Wrap a block with error handling
  def with_handling(source:, context: {})
    retries = 0
    max_retries = 2

    begin
      yield
    rescue StandardError => e
      result = handle(e, source: source, context: context)

      case result[:strategy]
      when :retry
        retries += 1
        if retries <= max_retries
          sleep(exponential_backoff(retries))
          retry
        else
          result = handle(e, source: source, context: context.merge(retries_exhausted: true))
        end
      when :fallback
        # Caller should handle fallback
        raise FallbackRequired.new(result[:fallback_model], result[:message])
      when :escalate
        # Trip circuit breaker
        CircuitBreakerService.new(conversation).trip!(
          reason: result[:message],
          requires_human: true
        )
      end

      result
    end
  end

  private

  def log_error(error, source, context)
    error_type = classify_error(error)

    ConversationError.create!(
      conversation: conversation,
      source: source.to_s,
      error_type: error_type,
      error_message: error.message,
      context: context.merge(
        backtrace: error.backtrace&.first(5),
        timestamp: Time.current.iso8601
      ),
      handled: false
    )
  end

  def classify_error(error)
    case error
    when Timeout::Error, Net::OpenTimeout, Net::ReadTimeout
      'timeout'
    when JSON::ParserError
      'parse_error'
    else
      message = error.message.downcase
      if message.include?('rate limit')
        'rate_limit'
      elsif message.include?('api') || message.include?('request failed')
        'api_error'
      elsif message.include?('invalid') || message.include?('validation')
        'validation_error'
      else
        'unknown'
      end
    end
  end

  def determine_strategy(error_record)
    error_type = error_record.error_type
    recent_same_errors = ConversationError.where(conversation: conversation)
                                          .where(error_type: error_type)
                                          .where('created_at > ?', 5.minutes.ago)
                                          .count

    retry_limit = RETRY_LIMITS[error_type] || 0

    if recent_same_errors <= retry_limit
      :retry
    elsif error_type.in?(%w[api_error timeout rate_limit])
      :fallback
    elsif error_type.in?(%w[parse_error invalid_response])
      :graceful
    else
      :escalate
    end
  end

  def execute_strategy(strategy, _error_record)
    case strategy
    when :retry
      {
        strategy: :retry,
        message: 'Retrying operation...',
        wait: exponential_backoff(1)
      }
    when :fallback
      fallback_model = select_fallback_model
      {
        strategy: :fallback,
        message: 'Switching to fallback model',
        fallback_model: fallback_model
      }
    when :graceful
      inject_apology_message
      {
        strategy: :graceful,
        message: 'I apologize, I encountered an issue. Let me try a different approach.'
      }
    when :escalate
      {
        strategy: :escalate,
        message: 'Multiple errors detected - requesting human review'
      }
    end
  end

  def select_fallback_model
    current_model = conversation.actor_model
    FALLBACK_MODELS.find { |m| m != current_model } || FALLBACK_MODELS.first
  end

  def inject_apology_message
    conversation.messages.create!(
      role: 'assistant',
      content: 'I apologize, I encountered a brief issue. Let me continue...'
    )
  end

  def exponential_backoff(attempt)
    (2**attempt) + rand(0.0..1.0)
  end

  # Custom exception for fallback requirement
  class FallbackRequired < StandardError
    attr_reader :fallback_model

    def initialize(model, message)
      @fallback_model = model
      super(message)
    end
  end
end
