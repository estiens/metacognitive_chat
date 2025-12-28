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

  # Broadcast that director job has been enqueued (immediate feedback)
  def self.broadcast_director_enqueued(conversation)
    broadcast_to(conversation, {
                   type: 'director_enqueued'
                 })
  end

  # Broadcast that director has started processing
  def self.broadcast_director_started(conversation, snapshot_id: nil)
    broadcast_to(conversation, {
                   type: 'director_started',
                   snapshot_id: snapshot_id
                 })
  end

  # Broadcast that director has completed
  def self.broadcast_director_completed(conversation)
    broadcast_to(conversation, {
                   type: 'director_completed'
                 })
  end

  # Broadcast that director has failed (sanitized message only)
  def self.broadcast_director_failed(conversation, message: nil)
    broadcast_to(conversation, {
                   type: 'director_failed',
                   message: message || 'Director processing failed'
                 })
  end

  # Broadcast a generic error to the conversation (sanitized)
  def self.broadcast_error(conversation, message:, error_code: nil)
    broadcast_to(conversation, {
                   type: 'error',
                   message: message,
                   error_code: error_code
                 })
  end

  # Broadcast that chat is ready (after any blocking operation)
  def self.broadcast_chat_ready(conversation)
    broadcast_to(conversation, {
                   type: 'chat_ready'
                 })
  end
end
