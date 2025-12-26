# frozen_string_literal: true

class DirectorAnalysisJob < ApplicationJob
  queue_as :default

  def perform(conversation_id, trigger_message_id = nil)
    conversation = Conversation.find(conversation_id)
    trigger_message = trigger_message_id ? Message.find(trigger_message_id) : nil

    orchestrator = DirectorOrchestrator.new(conversation)
    result = orchestrator.analyze_and_act(trigger_message: trigger_message)

    Rails.logger.info("Director analysis for conversation ##{conversation_id}: #{result.to_json}")

    # Broadcast result if using ActionCable
    # ConversationChannel.broadcast_to(conversation, { type: "director_update", data: result })

    result
  end
end
