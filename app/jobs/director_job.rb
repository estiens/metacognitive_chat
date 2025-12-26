# frozen_string_literal: true

class DirectorJob
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 2

  def perform(conversation_id)
    conversation = Conversation.find(conversation_id)

    # Create a processing snapshot to indicate we're working
    snapshot = conversation.context_snapshots.create!(
      status: :processing,
      content: '', # Will be filled when complete
      metadata: { started_at: Time.current.iso8601 }
    )

    begin
      # Run the director
      director = DirectorService.new(conversation)
      context_preamble = director.run

      if context_preamble.present?
        snapshot.mark_completed!(
          context_preamble,
          {
            messages_compressed: conversation.messages_for_director.count,
            completed_at: Time.current.iso8601
          }
        )

        Rails.logger.info("Director pass completed for conversation ##{conversation_id}")

        # Broadcast completion via ActionCable
      else
        snapshot.mark_failed!('No messages to compress')
      end
      ChatChannel.broadcast_director_completed(conversation)
    rescue StandardError => e
      snapshot.mark_failed!(e.message)
      Rails.logger.error("Director job failed for conversation ##{conversation_id}: #{e.message}")
      raise e # Re-raise for Sidekiq retry
    end
  end
end
