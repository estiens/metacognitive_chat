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
  def chat(user_content, stream: false)
    # Check circuit breaker first
    breaker_status = check_circuit_breaker
    return breaker_status if breaker_status[:blocked]

    # Check if we're waiting for a director pass
    return { error: 'Waiting for context processing', waiting: true } if conversation.waiting_for_director?

    # Save user message
    user_message = conversation.messages.create!(
      role: 'user',
      content: user_content
    )

    # Build messages for the actor
    messages = conversation.messages_for_actor

    # Create placeholder for assistant message (for streaming)
    assistant_message = conversation.messages.create!(
      role: 'assistant',
      content: ''
    )

    # Get response from LLM with error handling
    response_content = nil
    error_handler = ErrorHandlerService.new(conversation)

    begin
      if stream
        response_content = stream_response_cable(messages, assistant_message)
      else
        response_content = get_response(messages)
        assistant_message.update!(content: response_content)
      end
    rescue StandardError => e
      result = error_handler.handle(e, source: :actor, context: { user_content: user_content })

      case result[:strategy]
      when :fallback
        # Retry with fallback model
        response_content = get_response_with_model(messages, result[:fallback_model])
        assistant_message.update!(content: response_content)
      when :graceful
        response_content = result[:message]
        assistant_message.update!(content: response_content)
      when :escalate
        return {
          error: result[:message],
          escalated: true,
          user_message: user_message,
          assistant_message: assistant_message
        }
      else
        raise e
      end
    end

    # Check circuit breaker after response (for safety patterns)
    CircuitBreakerService.new(conversation).check!

    # Check if director should run
    director_triggered = false
    if conversation.needs_director_pass?
      DirectorJob.perform_async(conversation.id)
      ChatChannel.broadcast_director_started(conversation)
      director_triggered = true
    end

    # Trigger any adjuncts that are due (fire-and-forget)
    adjuncts_triggered = trigger_adjuncts

    {
      user_message: user_message,
      assistant_message: assistant_message.reload,
      response: response_content,
      director_triggered: director_triggered,
      adjuncts_triggered: adjuncts_triggered,
      turn_count: conversation.turn_count
    }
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
    return { blocked: false } unless breaker

    unless breaker.allows_continuation?
      return {
        blocked: true,
        error: breaker.reason,
        requires_human: breaker.needs_human?,
        status: breaker.status
      }
    end

    { blocked: false }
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
    get_response_with_model(messages, conversation.actor_model)
  end

  def get_response_with_model(messages, model)
    client = OpenRouter::Client.new
    response = client.complete(
      messages,
      model: model,
      max_tokens: 4000,
      temperature: 0.7
    )
    response.content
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
    client = OpenRouter::Client.new
    full_content = ''

    client.stream_complete(
      messages,
      model: conversation.actor_model,
      max_tokens: 4000,
      temperature: 0.7
    ) do |chunk|
      if chunk.content
        full_content += chunk.content

        # Broadcast chunk via ActionCable
        ChatChannel.broadcast_chunk(
          conversation,
          chunk.content,
          message_id: assistant_message.id
        )
      end
    end

    # Update message with full content
    assistant_message.update!(content: full_content)

    # Broadcast completion
    ChatChannel.broadcast_complete(
      conversation,
      message_id: assistant_message.id,
      full_content: full_content
    )

    full_content
  end

  def get_response_with_overrides(messages, overrides = {})
    client = OpenRouter::Client.new

    params = {
      max_tokens: overrides[:max_tokens] || 4000,
      temperature: overrides[:temperature] || 0.7
    }
    params[:min_p] = overrides[:min_p] if overrides[:min_p]
    params[:top_p] = overrides[:top_p] if overrides[:top_p]

    response = client.complete(
      messages,
      model: overrides[:model] || conversation.actor_model,
      **params
    )
    response.content
  end

  def stream_response_with_overrides(messages, assistant_message, overrides = {})
    client = OpenRouter::Client.new
    full_content = ''

    params = {
      max_tokens: overrides[:max_tokens] || 4000,
      temperature: overrides[:temperature] || 0.7
    }
    params[:min_p] = overrides[:min_p] if overrides[:min_p]
    params[:top_p] = overrides[:top_p] if overrides[:top_p]

    client.stream_complete(
      messages,
      model: overrides[:model] || conversation.actor_model,
      **params
    ) do |chunk|
      if chunk.content
        full_content += chunk.content

        yield(chunk.content) if block_given?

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
end
