# frozen_string_literal: true

module Tools
  class GiveNoteHandler < BaseHandler
    def execute
      target = find_target_agent(input[:target_agent_name])

      # Create note interaction (will be included in agent's effective prompt)
      create_interaction(
        to_agent: target,
        type: :note,
        content: input[:content],
        metadata: { note_type: input[:note_type] }
      )

      succeed({
                success: true,
                message: "Note sent to #{target.name}",
                target_agent: target.name,
                note_type: input[:note_type],
                note_preview: input[:content].truncate(100)
              })
    rescue ArgumentError => e
      raise(e.message)
    end
  end
end
