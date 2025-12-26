# frozen_string_literal: true

class MetaLoopTriggerJob < ApplicationJob
  queue_as :meta_loops

  def perform(conversation_id)
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation

    runner = MetaLoopRunner.new
    results = runner.run(conversation)

    # Log results for debugging
    Rails.logger.info "MetaLoop results for conversation #{conversation_id}: #{results.to_json}"

    results
  end
end
