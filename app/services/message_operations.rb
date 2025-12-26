# frozen_string_literal: true

# MessageOperations - Retry and Edit operations for messages
#
# Two distinct operations:
#   - Retry: Re-run the last actor response (same context, new generation)
#   - Edit: Modify a previous user message (fork from that point)
#
# For MVP: Only works with raw chat history (pre-compression).
# Post-compression editing would require invalidating and re-running director.
#
class MessageOperations
  attr_reader :conversation

  def initialize(conversation)
    @conversation = conversation
  end

  # --- Retry ---

  # Retry the last assistant response
  # Same context, new generation (different sampling possible)
  def retry_last(sampling_overrides: {})
    last_assistant = conversation.messages.where(role: 'assistant').order(:created_at).last
    raise 'No assistant message to retry' unless last_assistant

    # Get context up to (but not including) the last assistant message
    context = messages_before(last_assistant)

    # Mark old response as superseded
    last_assistant.update!(
      metadata: (last_assistant.metadata || {}).merge(
        'superseded' => true,
        'superseded_at' => Time.current
      )
    )

    # Generate new response
    actor_service = ActorService.new(conversation)
    new_response = actor_service.chat_with_context(context, sampling_overrides: sampling_overrides)

    {
      operation: :retry,
      old_message_id: last_assistant.id,
      new_message: new_response,
      context_length: context.length
    }
  end

  # Retry with streaming
  def retry_last_streaming(sampling_overrides: {}, &block)
    last_assistant = conversation.messages.where(role: 'assistant').order(:created_at).last
    raise 'No assistant message to retry' unless last_assistant

    context = messages_before(last_assistant)

    last_assistant.update!(
      metadata: (last_assistant.metadata || {}).merge('superseded' => true)
    )

    actor_service = ActorService.new(conversation)
    actor_service.stream_chat_with_context(context, sampling_overrides: sampling_overrides, &block)
  end

  # --- Edit ---

  # Edit a previous user message
  # Updates the message content, keeps subsequent messages
  # Actor will see the edited version on next turn
  def edit_message(message_id, new_content)
    message = conversation.messages.find(message_id)
    raise 'Can only edit user messages' unless message.role == 'user'
    raise 'Cannot edit compressed messages' if message_is_compressed?(message)

    # Store original for history
    original_content = message.content

    message.update!(
      content: new_content,
      metadata: (message.metadata || {}).merge(
        'edited' => true,
        'edited_at' => Time.current,
        'original_content' => original_content,
        'edit_count' => (message.metadata&.dig('edit_count') || 0) + 1
      )
    )

    {
      operation: :edit,
      message_id: message.id,
      original_content: original_content,
      new_content: new_content
    }
  end

  # Edit and regenerate: Edit message, then regenerate all subsequent assistant responses
  def edit_and_regenerate(message_id, new_content)
    message = conversation.messages.find(message_id)
    raise 'Can only edit user messages' unless message.role == 'user'
    raise 'Cannot edit compressed messages' if message_is_compressed?(message)

    # Edit the message
    edit_result = edit_message(message_id, new_content)

    # Find subsequent assistant messages
    subsequent_assistants = conversation.messages
                                        .where(role: 'assistant')
                                        .where('created_at > ?', message.created_at)
                                        .order(:created_at)

    # Mark them as superseded (don't delete - keep history)
    subsequent_assistants.update_all(
      "metadata = COALESCE(metadata, '{}') || '{\"superseded\": true}'"
    )

    # Regenerate from the edited point
    # For MVP, just regenerate the immediate next response
    context = messages_up_to_and_including(message)

    actor_service = ActorService.new(conversation)
    new_response = actor_service.chat_with_context(context)

    {
      operation: :edit_and_regenerate,
      edited_message: edit_result,
      superseded_count: subsequent_assistants.count,
      new_response: new_response
    }
  end

  # --- Helpers ---

  # Check if we can edit (not in compressed section)
  def can_edit?(message)
    return false unless message.role == 'user'
    return false if message_is_compressed?(message)

    true
  end

  # Get editable messages (user messages in raw section)
  def editable_messages
    # If there's a context snapshot, only messages after it are editable
    last_snapshot = conversation.context_snapshots.completed.order(:created_at).last

    if last_snapshot
      conversation.messages
                  .where(role: 'user')
                  .where('created_at > ?', last_snapshot.created_at)
                  .order(:created_at)
    else
      conversation.messages.where(role: 'user').order(:created_at)
    end
  end

  # Get edit history for a message
  def edit_history(message_id)
    message = conversation.messages.find(message_id)

    if message.metadata&.dig('edited')
      {
        current_content: message.content,
        original_content: message.metadata['original_content'],
        edit_count: message.metadata['edit_count'],
        last_edited_at: message.metadata['edited_at']
      }
    else
      { edited: false }
    end
  end

  private

  def messages_before(message)
    conversation.messages
                .where('created_at < ?', message.created_at)
                .order(:created_at)
                .map { |m| { role: m.role, content: m.content } }
  end

  def messages_up_to_and_including(message)
    conversation.messages
                .where('created_at <= ?', message.created_at)
                .order(:created_at)
                .map { |m| { role: m.role, content: m.content } }
  end

  def message_is_compressed?(message)
    # Check if this message is before the last compression
    last_snapshot = conversation.context_snapshots.completed.order(:created_at).last
    return false unless last_snapshot

    message.created_at < last_snapshot.created_at
  end
end
