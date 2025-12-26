# frozen_string_literal: true

module Tools
  class RequestRevisionHandler < BaseHandler
    def execute
      target = find_target_agent(input[:target_agent_name])

      # Create revision request interaction
      create_interaction(
        to_agent: target,
        type: :revision_request,
        content: input[:feedback],
        metadata: { aspects: input[:aspects] || [] }
      )

      succeed({
                success: true,
                message: "Revision requested from #{target.name}",
                target_agent: target.name,
                feedback: input[:feedback],
                aspects: input[:aspects]
              })
    rescue ArgumentError => e
      raise(e.message)
    end
  end
end
