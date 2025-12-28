# frozen_string_literal: true

# Job to process parallel chat requests - queries multiple models simultaneously
# and streams responses back via ActionCable
class ParallelChatJob
  include Sidekiq::Job

  sidekiq_options queue: 'default', retry: 1

  # Throttle broadcasts to prevent overwhelming Redis/WebSocket (100ms interval)
  BROADCAST_THROTTLE_MS = 100

  def perform(conversation_id, user_message_id, assistant_message_ids)
    @conversation = Conversation.find(conversation_id)
    @user_message = Message.find(user_message_id)
    @assistant_messages = Message.where(id: assistant_message_ids).index_by(&:id)

    # Process each model in parallel using threads
    # Wrap in executor and connection pool to prevent connection exhaustion
    threads = assistant_message_ids.map do |message_id|
      Thread.new do
        Rails.application.executor.wrap do
          ActiveRecord::Base.connection_pool.with_connection do
            model_id = @assistant_messages[message_id].metadata['model_id']
            context_messages = build_context_for_model(model_id)
            process_model_response(message_id, context_messages)
          end
        end
      end
    end

    # Wait for all threads to complete
    threads.each(&:join)

    # Broadcast completion
    broadcast_all_complete
  end

  private

  def build_context_for_model(model_id)
    # Get model-specific system prompt (or shared default)
    system_prompt = @conversation.system_prompt_for_model(model_id)

    messages = [{ role: 'system', content: system_prompt }]

    # Get recent messages excluding the placeholder assistant messages
    messages += @conversation.messages
                             .where.not(id: @assistant_messages.keys)
                             .where(role: %w[user assistant])
                             .order(:created_at)
                             .last(10)
                             .map do |msg|
      { role: msg.role, content: msg.content }
    end

    messages
  end

  def process_model_response(message_id, context_messages)
    message = @assistant_messages[message_id]
    model_id = message.metadata['model_id']
    model_label = message.metadata['model_label']

    # Update status to streaming
    message.update!(metadata: message.metadata.merge('status' => 'streaming'))
    broadcast_status(message, 'streaming')

    begin
      full_content = ''
      last_broadcast_at = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
      pending_chunks = ''

      # Stream the response with throttled broadcasting
      LlmClient.new(model: model_id).stream(context_messages) do |chunk|
        full_content += chunk
        pending_chunks += chunk

        # Only broadcast if enough time has passed since last broadcast
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
        if now - last_broadcast_at >= BROADCAST_THROTTLE_MS
          broadcast_chunk(message, pending_chunks, full_content)
          pending_chunks = ''
          last_broadcast_at = now
        end
      end

      # Broadcast any remaining chunks
      broadcast_chunk(message, pending_chunks, full_content) if pending_chunks.present?

      # Save the final content
      message.update!(
        content: full_content,
        metadata: message.metadata.merge('status' => 'complete')
      )
      broadcast_complete(message, full_content)

    rescue StandardError => e
      Rails.logger.error "[ParallelChatJob] Error for #{model_label}: #{e.message}"
      message.update!(
        content: "Error: #{e.message}",
        metadata: message.metadata.merge('status' => 'error', 'error' => e.message)
      )
      broadcast_error(message, e.message)
    end
  end

  def broadcast_chunk(message, chunk, full_content)
    ActionCable.server.broadcast(
      "chat_#{@conversation.id}",
      {
        type: 'parallel_chunk',
        message_id: message.id,
        model_label: message.metadata['model_label'],
        chunk: chunk,
        content: full_content
      }
    )
  end

  def broadcast_status(message, status)
    ActionCable.server.broadcast(
      "chat_#{@conversation.id}",
      {
        type: 'parallel_status',
        message_id: message.id,
        model_label: message.metadata['model_label'],
        status: status
      }
    )
  end

  def broadcast_complete(message, content)
    ActionCable.server.broadcast(
      "chat_#{@conversation.id}",
      {
        type: 'parallel_complete',
        message_id: message.id,
        model_label: message.metadata['model_label'],
        content: content
      }
    )
  end

  def broadcast_error(message, error)
    ActionCable.server.broadcast(
      "chat_#{@conversation.id}",
      {
        type: 'parallel_error',
        message_id: message.id,
        model_label: message.metadata['model_label'],
        error: error
      }
    )
  end

  def broadcast_all_complete
    ActionCable.server.broadcast(
      "chat_#{@conversation.id}",
      {
        type: 'parallel_all_complete',
        conversation_id: @conversation.id
      }
    )
  end
end
