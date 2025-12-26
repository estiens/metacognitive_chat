# frozen_string_literal: true

module Tools
  class InjectContextHandler < BaseHandler
    def execute
      # Create a system message with the injected context
      position = input[:position] || 'before_last_message'
      visibility = input[:visibility] || 'actor_only'

      # Store as a special message or context snapshot
      conversation.context_snapshots.create!(
        snapshot_type: :injected_context,
        content: input[:content],
        metadata: {
          position: position,
          visibility: visibility,
          injected_by: agent.name,
          tool_run_id: tool_run.id
        }
      )

      # If targeting a specific agent, create an interaction
      if visibility == 'actor_only' && conversation.actor
        create_interaction(
          to_agent: conversation.actor,
          type: :context_injection,
          content: input[:content],
          metadata: { position: position }
        )
      end

      succeed({
                success: true,
                message: "Context injected at #{position}",
                position: position,
                visibility: visibility,
                content_preview: input[:content].truncate(100)
              })
    end
  end
end
