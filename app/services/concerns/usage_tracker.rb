# frozen_string_literal: true

# UsageTracker - Track LLM usage (tokens, cost, response time)
#
# Include in services that make LLM calls.
# Extracts usage from open_router_enhanced responses.
#
module UsageTracker
  extend ActiveSupport::Concern

  # Wrap an LLM call and track usage
  def with_usage_tracking(operation:)
    start_time = Time.current
    response = yield
    record_usage(response, start_time, operation)
    response
  rescue StandardError => e
    record_error(e, start_time, operation)
    raise
  end

  private

  def record_usage(response, start_time, operation)
    return unless conversation.respond_to?(:usage_logs)

    response_time_ms = ((Time.current - start_time) * 1000).round
    usage = extract_usage_from_response(response)

    conversation.usage_logs.create!(
      operation: operation.to_s,
      model_id: usage[:model],
      prompt_tokens: usage[:prompt_tokens],
      completion_tokens: usage[:completion_tokens],
      total_tokens: usage[:total_tokens],
      cost: usage[:cost],
      response_time_ms: response_time_ms,
      metadata: {
        primitive: self.class.name.demodulize.underscore,
        turn_count: conversation.turn_count
      }
    )
  rescue StandardError => e
    Rails.logger.warn("[UsageTracker] Failed to record usage: #{e.message}")
  end

  def record_error(error, start_time, operation)
    return unless conversation.respond_to?(:usage_logs)

    response_time_ms = ((Time.current - start_time) * 1000).round

    conversation.usage_logs.create!(
      operation: operation.to_s,
      model_id: 'error',
      prompt_tokens: 0,
      completion_tokens: 0,
      total_tokens: 0,
      cost: 0,
      response_time_ms: response_time_ms,
      metadata: {
        primitive: self.class.name.demodulize.underscore,
        error: error.class.name,
        error_message: error.message.truncate(500)
      }
    )
  rescue StandardError => e
    Rails.logger.warn("[UsageTracker] Failed to record error: #{e.message}")
  end

  def extract_usage_from_response(response)
    # Handle different response types from open_router_enhanced
    if response.respond_to?(:usage)
      {
        model: response.model || 'unknown',
        prompt_tokens: response.usage&.prompt_tokens || 0,
        completion_tokens: response.usage&.completion_tokens || 0,
        total_tokens: response.usage&.total_tokens || 0,
        cost: response.usage&.cost || calculate_cost(response)
      }
    elsif response.is_a?(Hash) && response[:usage]
      {
        model: response[:model] || 'unknown',
        prompt_tokens: response[:usage][:prompt_tokens] || 0,
        completion_tokens: response[:usage][:completion_tokens] || 0,
        total_tokens: response[:usage][:total_tokens] || 0,
        cost: response[:usage][:cost] || 0
      }
    else
      { model: 'unknown', prompt_tokens: 0, completion_tokens: 0, total_tokens: 0, cost: 0 }
    end
  end

  def calculate_cost(response)
    # Rough cost estimate if not provided
    # Based on typical OpenRouter pricing
    return 0 unless response.respond_to?(:usage)

    prompt = response.usage&.prompt_tokens || 0
    completion = response.usage&.completion_tokens || 0

    # Rough average: $0.001 per 1K tokens
    ((prompt + completion) / 1000.0) * 0.001
  end
end
