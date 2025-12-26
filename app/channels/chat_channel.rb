# frozen_string_literal: true

class ChatChannel < ApplicationCable::Channel
  def subscribed
    conversation = Conversation.find_by(id: params[:conversation_id])

    if conversation
      stream_for conversation
    else
      reject
    end
  end

  def unsubscribed
    # Cleanup if needed
  end

  # Broadcast a chunk of streamed response
  # Called from ActorService during streaming
  def self.broadcast_chunk(conversation, chunk, message_id:)
    broadcast_to(conversation, {
                   type: 'chunk',
                   message_id: message_id,
                   content: chunk
                 })
  end

  # Broadcast that streaming is complete
  def self.broadcast_complete(conversation, message_id:, full_content:)
    broadcast_to(conversation, {
                   type: 'complete',
                   message_id: message_id,
                   content: full_content
                 })
  end

  # Broadcast that director has started
  def self.broadcast_director_started(conversation)
    broadcast_to(conversation, {
                   type: 'director_started'
                 })
  end

  # Broadcast that director has completed
  def self.broadcast_director_completed(conversation)
    broadcast_to(conversation, {
                   type: 'director_completed'
                 })
  end
end
