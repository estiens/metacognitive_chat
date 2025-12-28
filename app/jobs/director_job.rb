# frozen_string_literal: true

class DirectorJob
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 2

  def perform(conversation_id, snapshot_id = nil)
    conversation = Conversation.find(conversation_id)

    # Use existing snapshot or create a new one
    snapshot = if snapshot_id
                 ContextSnapshot.find(snapshot_id)
               else
                 conversation.context_snapshots.create!(
                   status: :processing,
                   compressed_context: '',
                   key_points: { started_at: Time.current.iso8601 },
                   heartbeat_at: Time.current
                 )
               end

    # Broadcast that the job has started processing
    ChatChannel.broadcast_director_started(conversation, snapshot_id: snapshot.id)

    # Initial heartbeat
    snapshot.touch_heartbeat!

    begin
      # Run the director
      director = DirectorService.new(conversation)

      # Update heartbeat before potentially long operation
      snapshot.touch_heartbeat!

      context_preamble = director.run

      # Final heartbeat
      snapshot.touch_heartbeat!

      if context_preamble.present?
        snapshot.mark_completed!(
          context_preamble,
          {
            messages_compressed: conversation.messages_for_director.count,
            completed_at: Time.current.iso8601
          }
        )

        Rails.logger.info("Director pass completed for conversation ##{conversation_id}")
        ChatChannel.broadcast_director_completed(conversation)
      else
        snapshot.mark_failed!('No messages to compress')
        ChatChannel.broadcast_director_failed(conversation, message: 'No messages to compress')
      end
    rescue StandardError => e
      snapshot.mark_failed!(e.message)
      Rails.logger.error("Director job failed for conversation ##{conversation_id}: #{e.message}")

      # Broadcast failure with sanitized message (don't expose internal details)
      ChatChannel.broadcast_director_failed(conversation, message: 'Director analysis failed')

      raise e # Re-raise for Sidekiq retry
    end
  end
end
