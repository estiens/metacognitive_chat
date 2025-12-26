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
    @llm_client ||= LlmClient.new(model: conversation.actor_model)
  end

  # Chat with explicit context (for retry/edit operations)
  def chat_with_context(context, sampling_overrides: {})
    assistant_message = conversation.messages.create!(
      role: 'assistant',
      content: ''
    )

    response_content = get_response_with_overrides(context, sampling_overrides)
    assistant_message.update!(content: response_content)
    assistant_message
  end

  # Stream chat with explicit context
  def stream_chat_with_context(context, sampling_overrides: {}, &block)
    assistant_message = conversation.messages.create!(
      role: 'assistant',
      content: ''
    )

    stream_response_with_overrides(context, assistant_message, sampling_overrides, &block)
    assistant_message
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

  def get_response_with_overrides(messages, overrides = {})
    params = overrides.slice(:max_tokens, :temperature, :min_p, :top_p)
    llm_client.complete(messages, model: overrides[:model], **params)
  end

  def stream_response_with_overrides(messages, assistant_message, overrides = {})
    params = overrides.slice(:max_tokens, :temperature, :min_p, :top_p)

    full_content = llm_client.stream(messages, model: overrides[:model], **params) do |chunk|
      yield(chunk.content) if block_given? && chunk.content

      if chunk.content
        ChatChannel.broadcast_chunk(
          conversation,
          chunk.content,
          message_id: assistant_message.id
        )
      end
    end

    assistant_message.update!(content: full_content)

    ChatChannel.broadcast_complete(
      conversation,
      message_id: assistant_message.id,
      full_content: full_content
    )

    full_content
  end

  # Guard checks before processing chat
  def check_chat_guards
    breaker_result = check_circuit_breaker
    return breaker_result if breaker_result.failure?

    if conversation.waiting_for_director?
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
    response_content = if stream
                         stream_response_cable(messages, assistant_message)
                       else
                         get_response(messages)
                       end

    assistant_message.update!(content: response_content) unless stream
    response_content
  rescue StandardError => e
    handle_chat_error(e, user_message, user_content)
  end

  # Handle errors during chat
  def handle_chat_error(error, user_message, user_content)
    Rails.logger.error("[ActorService] Chat error: #{error.message}")

    conversation.conversation_errors.create!(
      error_type: 'llm_error',
      message: error.message,
      context: { user_content: user_content.truncate(500) }
    )

    user_message&.destroy

    ServiceResult.failure(
      "Failed to get response: #{error.message}",
      error_type: :llm_error
    )
  end

  # Post-response processing (adjuncts, director)
  def post_response_processing
    trigger_adjuncts
    maybe_trigger_director
  end

  # Trigger director pass if conditions are met
  def maybe_trigger_director
    return unless conversation.should_run_director?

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
