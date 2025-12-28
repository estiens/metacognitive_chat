# frozen_string_literal: true

class ChatResponseJob
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 2

  def perform(conversation_id, user_message_id, assistant_message_id)
    conversation = Conversation.find(conversation_id)
    Message.find(user_message_id)
    assistant_message = Message.find(assistant_message_id)

    # Build context for LLM
    messages = conversation.messages_for_actor

    # Get the LLM client
    llm_client = LlmClient.new(model: conversation.actor_model)

    begin
      # Stream response via ActionCable (this broadcasts chunks and completion)
      full_content = llm_client.stream_to_cable(
        messages,
        conversation: conversation,
        message_id: assistant_message.id
      )

      # Save the final content
      assistant_message.update!(content: full_content)

      # Post-response processing (adjuncts, director, title generation)
      ActorService.new(conversation).run_post_response_hooks
    rescue StandardError => e
      Rails.logger.error("[ChatResponseJob] Error: #{e.message}")
      Rails.logger.error(e.backtrace.first(10).join("\n"))

      # Log the error
      conversation.conversation_errors.create!(
        source: 'actor',
        error_type: 'api_error',
        error_message: e.message,
        context: { user_message_id: user_message_id }
      )

      # Remove the empty assistant message (idempotent - safe for retries)
      assistant_message.destroy if assistant_message.persisted?

      # Broadcast error to client
      ChatChannel.broadcast_error(
        conversation,
        message: 'Failed to get response. Please try again.',
        error_code: 'llm_error'
      )

      # Re-enable input
      ChatChannel.broadcast_chat_ready(conversation)

      raise e # Re-raise for Sidekiq retry
    end
  end
end
