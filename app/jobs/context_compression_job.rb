# frozen_string_literal: true

class ContextCompressionJob < ApplicationJob
  queue_as :context

  def perform(conversation_id, options = {})
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation

    manager = ContextManager.new
    result = manager.compress(conversation, options.symbolize_keys)

    Rails.logger.info "Context compression for conversation #{conversation_id}: #{result.to_json}"

    result
  end
end
