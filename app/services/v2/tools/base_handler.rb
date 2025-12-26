# frozen_string_literal: true

module Tools
  class BaseHandler
    attr_reader :tool_run, :conversation, :agent

    def initialize(tool_run)
      @tool_run = tool_run
      @conversation = tool_run.conversation
      @agent = tool_run.agent
    end

    def execute
      raise NotImplementedError, "#{self.class} must implement #execute"
    end

    protected

    def input
      @input ||= tool_run.input.with_indifferent_access
    end

    def succeed(output_data)
      tool_run.succeed!(output_data)
      output_data
    end

    def fail(error_message)
      tool_run.fail!(error_message)
      { error: error_message }
    end

    def find_target_agent(name)
      conversation.agents.find_by!(name: name)
    rescue ActiveRecord::RecordNotFound
      raise ArgumentError, "Agent '#{name}' not found in conversation"
    end

    def create_interaction(to_agent:, type:, content:, metadata: {})
      AgentInteraction.create!(
        conversation: conversation,
        from_agent: agent,
        to_agent: to_agent,
        tool_run: tool_run,
        interaction_type: type,
        content: content,
        metadata: metadata
      )
    end
  end
end
