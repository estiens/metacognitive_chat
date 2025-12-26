# frozen_string_literal: true

class MultiPerspectiveJob < ApplicationJob
  queue_as :llm_queries

  def perform(conversation_id, query_text, _options = {})
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation

    meta_loop = conversation.meta_loops.find_by(loop_type: 'multi_perspective')
    return unless meta_loop

    runner = MetaLoopRunner.new
    result = runner.run_multi_perspective(conversation, meta_loop, query: query_text)

    # Broadcast result if ActionCable is configured
    if defined?(ActionCable)
      ActionCable.server.broadcast(
        "conversation_#{conversation_id}",
        { type: 'multi_perspective_complete', data: result }
      )
    end

    result
  end
end
