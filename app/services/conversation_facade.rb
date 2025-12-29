# frozen_string_literal: true

# ConversationFacade - Clean API for all conversation operations
#
# Single entry point that delegates to services and tracks usage.
#
# Usage:
#   convo = ConversationFacade.new(conversation)
#   convo.chat("hello")
#   convo.chat("compare", parallel: :qualitative_quantitative)
#   convo.retry_last
#   convo.edit_message(id, "new content")
#   convo.usage_summary
#
class ConversationFacade
  attr_reader :conversation

  def initialize(conversation)
    @conversation = conversation
  end

  # --- Main Chat ---

  def chat(content, stream: false, parallel: nil, synthesize: nil)
    start_time = Time.current

    result = if parallel
               parallel_chat(content, preset: parallel)
             elsif synthesize
               synthesized_chat(content, preset: synthesize)
             else
               standard_chat(content, stream: stream)
             end

    track_usage(result, start_time, operation: :chat)
    result
  end

  # --- Retry & Edit ---

  def retry_last(sampling: {})
    start_time = Time.current
    result = message_ops.retry_last(sampling_overrides: sampling)
    track_usage(result, start_time, operation: :retry)
    result
  end

  def edit_message(message_id, new_content, regenerate: false)
    start_time = Time.current

    result = if regenerate
               message_ops.edit_and_regenerate(message_id, new_content)
             else
               message_ops.edit_message(message_id, new_content)
             end

    track_usage(result, start_time, operation: :edit)
    result
  end

  # --- Director ---

  def trigger_director
    start_time = Time.current
    director_result = DirectorService.new(conversation).process

    # DirectorService now returns { content:, metadata: }
    # Handle both new hash format and legacy string format
    if director_result.is_a?(Hash)
      result = {
        content: director_result[:content],
        usage: {
          prompt_tokens: director_result[:metadata][:prompt_tokens],
          completion_tokens: director_result[:metadata][:completion_tokens],
          total_tokens: director_result[:metadata][:total_tokens]
        },
        primitive: 'director',
        assistant_message: {
          metadata: { 'model_id' => director_result[:metadata][:model_id] }
        }
      }

      track_usage(result, start_time, operation: :director)
      director_result[:content] # Return just the content
    else
      # Legacy string format (for backward compatibility/tests)
      track_usage({ content: director_result, primitive: 'director' }, start_time, operation: :director)
      director_result
    end
  end

  # --- Adjuncts ---

  def add_adjunct(type, interval: 10, model: nil)
    Adjunct.create_preset(
      conversation: conversation,
      type: type,
      interval: interval,
      model: model
    )
  end

  def add_observer(name:, prompt:, tools: [], interval: 10)
    Adjunct.create_observer(
      conversation: conversation,
      name: name,
      prompt: prompt,
      tools: tools,
      interval: interval
    )
  end

  def add_injector(name:, prompt:, interval: 5)
    Adjunct.create_injector(
      conversation: conversation,
      name: name,
      prompt: prompt,
      interval: interval
    )
  end

  # --- Settings ---

  def set_director_interval(n)
    conversation.update_settings!('director_interval' => n)
  end

  def set_model(model_id)
    conversation.update_settings!('actor_model' => model_id)
  end

  def set_sampling(params)
    conversation.update_settings!('sampling' => params)
  end

  # --- ChatOps ---

  def switch_model(model_id)
    chat_ops.perform(:switch_model, model: model_id)
  end

  def set_cost_tier(tier)
    chat_ops.perform(:adjust_cost_tier, tier: tier)
  end

  def set_difficulty(level)
    chat_ops.perform(:set_difficulty, level: level)
  end

  # --- Usage & Stats ---

  def usage_summary
    {
      total_tokens: conversation.usage_logs.sum(:total_tokens),
      total_cost: conversation.usage_logs.sum(:cost),
      total_response_time: conversation.usage_logs.sum(:response_time_ms),
      call_count: conversation.usage_logs.count,
      by_operation: usage_by_operation,
      by_model: usage_by_model
    }
  end

  def recent_usage(limit: 10)
    conversation.usage_logs.order(created_at: :desc).limit(limit)
  end

  # --- Status ---

  def status
    {
      turn_count: conversation.turn_count,
      waiting_for_director: conversation.waiting_for_director?,
      circuit_breaker: conversation.circuit_breaker&.status,
      active_adjuncts: conversation.adjuncts.enabled.count,
      last_director_run: conversation.context_snapshots.completed.last&.created_at,
      editable_messages: message_ops.editable_messages.count
    }
  end

  private

  def standard_chat(content, stream:)
    ActorService.new(conversation).chat(content, stream: stream)
  end

  def parallel_chat(content, preset:)
    ParallelConversationService.new(conversation, preset: preset).perform(content)
  end

  def synthesized_chat(content, preset:)
    # Get synthesis, then have Actor present it
    synth = MultiPerspectiveSynthesizer.new(conversation, preset: preset)
    synthesis_result = synth.perform(content)

    # Actor presents the synthesized result
    actor = ActorService.new(conversation)
    presentation = actor.chat(
      "Present this analysis naturally to the user:\n\n#{synthesis_result[:synthesis]}",
      stream: false
    )

    presentation.merge(synthesis: synthesis_result)
  end

  def message_ops
    @message_ops ||= MessageOperations.new(conversation)
  end

  def chat_ops
    @chat_ops ||= ChatOpsLoop.new(conversation)
  end

  def track_usage(result, start_time, operation:)
    response_time_ms = ((Time.current - start_time) * 1000).round

    # Extract usage from result if available (from open_router_enhanced)
    usage_data = extract_usage(result)

    conversation.usage_logs.create!(
      operation: operation.to_s,
      model_id: usage_data[:model],
      prompt_tokens: usage_data[:prompt_tokens],
      completion_tokens: usage_data[:completion_tokens],
      total_tokens: usage_data[:total_tokens],
      cost: usage_data[:cost],
      response_time_ms: response_time_ms,
      metadata: {
        turn_count: conversation.turn_count,
        primitive: usage_data[:primitive]
      }
    )
  rescue StandardError => e
    Rails.logger.warn("[ConversationFacade] Failed to track usage: #{e.message}")
  end

  def extract_usage(result)
    return default_usage_data unless result.is_a?(Hash)

    usage = result[:usage] || {}
    {
      model: result.dig(:assistant_message, :metadata, 'model_id') || conversation.actor_model,
      prompt_tokens: usage[:prompt_tokens] || 0,
      completion_tokens: usage[:completion_tokens] || 0,
      total_tokens: usage[:total_tokens] || 0,
      cost: usage[:cost] || 0,
      primitive: result[:primitive] || 'actor'
    }
  end

  def default_usage_data
    { model: conversation.actor_model, prompt_tokens: 0, completion_tokens: 0,
      total_tokens: 0, cost: 0, primitive: 'unknown' }
  end

  def usage_by_operation
    conversation.usage_logs
                .group(:operation)
                .select('operation, SUM(total_tokens) as tokens, SUM(cost) as cost, COUNT(*) as calls')
                .map { |r| { operation: r.operation, tokens: r.tokens, cost: r.cost, calls: r.calls } }
  end

  def usage_by_model
    conversation.usage_logs
                .group(:model_id)
                .select('model_id, SUM(total_tokens) as tokens, SUM(cost) as cost, COUNT(*) as calls')
                .map { |r| { model: r.model_id, tokens: r.tokens, cost: r.cost, calls: r.calls } }
  end
end
