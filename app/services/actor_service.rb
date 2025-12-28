# frozen_string_literal: true

# ActorService - Handles chat with the user
#
# The Actor receives:
# 1. Context preamble (from Director's compression) - if available
# 2. Last N actual messages - for continuity
# 3. New user message
#
# After responding, triggers Director pass if needed.
# Integrates with Circuit Breaker and Error Handler.
#
class ActorService
  attr_reader :conversation

  def initialize(conversation)
    @conversation = conversation
  end

  # Process a user message and get response
  # Options:
  #   stream: true - broadcast chunks via ActionCable
  #
  # Returns: ServiceResult
  #   - success: { user_message:, assistant_message:, response:, turn_count:, ... }
  #   - failure: error message with metadata (blocked:, waiting:, status:, etc.)
  def chat(user_content, stream: false)
    guard_result = check_chat_guards
    return guard_result if guard_result.failure?

    user_message, assistant_message = create_message_pair(user_content)
    messages = conversation.messages_for_actor

    response_result = fetch_response(messages, assistant_message, user_message, user_content, stream: stream)
    return response_result if response_result.is_a?(ServiceResult) && response_result.failure?

    response_content = response_result
    post_response_processing

    build_chat_result(user_message, assistant_message, response_content)
  end

  # Stream response with real-time chunks
  def stream_chat(user_content)
    chat(user_content, stream: true)
  end

  # Process a tool request from Actor (narrative → execution → result)
  def process_tool_request(request)
    coordinator = ToolCoordinatorService.new(conversation)
    coordinator.process(request)
  end

  # Post-response processing (adjuncts, director, title generation)
  # Public so ChatResponseJob can call it after streaming completes
  def run_post_response_hooks
    trigger_adjuncts
    maybe_trigger_director
    conversation.maybe_generate_title!
  end

  private

  def check_circuit_breaker
    breaker = conversation.circuit_breaker
    return ServiceResult.success(nil) unless breaker

    unless breaker.allows_continuation?
      return ServiceResult.failure(
        breaker.reason,
        blocked: true,
        requires_human: breaker.needs_human?,
        status: breaker.status
      )
    end

    ServiceResult.success(nil)
  end

  # Trigger adjuncts that are due at current turn
  def trigger_adjuncts
    adjuncts = conversation.adjuncts_to_trigger
    return [] if adjuncts.empty?

    adjuncts.map do |adjunct|
      AdjunctJob.perform_async(adjunct.id)
      adjunct.name
    end
  end

  def get_response(messages)
    llm_client.complete(messages)
  end

  def get_response_with_model(messages, model)
    llm_client.complete(messages, model: model)
  end

  def llm_client
    @llm_client ||= LlmClient.new(
      model: conversation.actor_model,
      **sampling_defaults
    )
  end

  def sampling_defaults
    params = conversation.sampling_params || {}
    {
      temperature: params['temperature']&.to_f,
      top_p: params['top_p']&.to_f,
      max_tokens: params['max_tokens']&.to_i
    }.compact
  end

  def stream_response_cable(messages, assistant_message)
    full_content = llm_client.stream_to_cable(
      messages,
      conversation: conversation,
      message_id: assistant_message.id
    )

    assistant_message.update!(content: full_content)
    full_content
  end

  # Guard checks before processing chat
  def check_chat_guards
    breaker_result = check_circuit_breaker
    return breaker_result if breaker_result.failure?

    # Use safe version - auto-clears stuck snapshots before checking
    if conversation.waiting_for_director_safe?
      return ServiceResult.failure(
        'Waiting for director analysis',
        waiting: true,
        status: :pending_director
      )
    end

    ServiceResult.success(nil)
  end

  # Create user and assistant message pair
  def create_message_pair(user_content)
    user_message = conversation.messages.create!(
      role: 'user',
      content: user_content
    )

    assistant_message = conversation.messages.create!(
      role: 'assistant',
      content: ''
    )

    [user_message, assistant_message]
  end

  # Fetch LLM response with error handling
  def fetch_response(messages, assistant_message, user_message, user_content, stream:)
    start_time = Time.current

    response_content = if stream
                         stream_response_cable(messages, assistant_message)
                       else
                         get_response_with_metadata(messages, assistant_message)
                       end

    # Update metadata with timing info
    response_time_ms = ((Time.current - start_time) * 1000).round
    update_message_metadata(assistant_message, response_time_ms)

    response_content
  rescue StandardError => e
    handle_chat_error(e, user_message, user_content)
  end

  # Get response and store metadata
  def get_response_with_metadata(messages, assistant_message)
    response = llm_client.complete_raw(messages)

    # Store metadata on assistant message
    assistant_message.update!(
      content: response.content,
      token_count: response.usage&.dig(:completion_tokens) || response.content.to_s.length / 4,
      metadata: {
        model_id: conversation.actor_model,
        prompt_tokens: response.usage&.dig(:prompt_tokens),
        completion_tokens: response.usage&.dig(:completion_tokens),
        total_tokens: response.usage&.dig(:total_tokens)
      }
    )

    response.content
  end

  # Update message metadata with response time
  def update_message_metadata(assistant_message, response_time_ms)
    existing = assistant_message.metadata || {}
    assistant_message.update!(
      metadata: existing.merge(
        'model_id' => conversation.actor_model,
        'response_time_ms' => response_time_ms
      )
    )
  end

  # Handle errors during chat
  def handle_chat_error(error, user_message, user_content)
    Rails.logger.error("[ActorService] Chat error: #{error.message}")

    conversation.conversation_errors.create!(
      source: 'actor',
      error_type: 'api_error',
      error_message: error.message,
      context: { user_content: user_content.truncate(500) }
    )

    user_message&.destroy

    ServiceResult.failure(
      "Failed to get response: #{error.message}",
      error_type: :api_error
    )
  end

  def post_response_processing
    run_post_response_hooks
  end

  # Trigger director pass if conditions are met
  def maybe_trigger_director
    return unless conversation.should_run_director?

    # Broadcast immediately for UI feedback before job is enqueued
    ChatChannel.broadcast_director_enqueued(conversation)

    DirectorJob.perform_async(conversation.id)
  end

  # Build final chat result
  def build_chat_result(user_message, assistant_message, response_content)
    ServiceResult.success(
      user_message: user_message,
      assistant_message: assistant_message,
      response: response_content,
      turn_count: conversation.reload.turn_count
    )
  end
end
