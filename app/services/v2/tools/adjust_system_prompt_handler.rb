# frozen_string_literal: true

module Tools
  class AdjustSystemPromptHandler < BaseHandler
    def execute
      target = find_target_agent(input[:target_agent_name])

      # Update prompt with version history
      target.update_prompt!(
        input[:new_prompt],
        changed_by: agent,
        reason: input[:reason],
        tool_run: tool_run
      )

      # Create interaction record
      create_interaction(
        to_agent: target,
        type: :prompt_adjustment,
        content: input[:new_prompt],
        metadata: { reason: input[:reason] }
      ).tap(&:apply!)

      succeed({
                success: true,
                message: "Updated #{target.name}'s system prompt",
                target_agent: target.name,
                new_prompt_preview: input[:new_prompt].truncate(200),
                reason: input[:reason]
              })
    rescue ArgumentError => e
      raise(e.message)
    end
  end
end
