# frozen_string_literal: true

# ToolCoordinatorService - Executes tools on Actor's behalf
#
# Actor stays in narrative space, Coordinator handles the messy implementation.
# Actor: "dim the lights and put on jazz"
# Coordinator: parses intent, calls APIs, returns natural language result
#
# Flow:
# 1. Actor produces response with tool intent (natural language)
# 2. Coordinator receives intent, maps to tools
# 3. Coordinator executes tools (possibly chaining)
# 4. Coordinator returns natural language result
# 5. Actor receives result, continues conversation
#
class ToolCoordinatorService
  attr_reader :conversation

  # Model used to parse intent and synthesize results
  COORDINATOR_MODEL = 'anthropic/claude-3-haiku'

  def initialize(conversation)
    @conversation = conversation
  end

  # Process a natural language tool request from Actor
  # Returns natural language result
  def process(request)
    # Step 1: Parse intent and identify tools
    tool_plan = plan_tools(request)
    return { success: false, result: "I couldn't understand that request." } if tool_plan.nil?

    # Step 2: Execute tools
    executions = execute_tools(tool_plan)

    # Step 3: Synthesize results into natural language
    result = synthesize_results(request, executions)

    {
      success: executions.all?(&:completed?),
      result: result,
      executions: executions
    }
  end

  private

  def plan_tools(request)
    available_tools = ToolDefinition.enabled.map do |td|
      {
        name: td.name,
        description: td.description,
        parameters: td.parameters_schema
      }
    end

    return nil if available_tools.empty?

    client = OpenRouter::Client.new
    response = client.complete(
      [
        {
          role: 'user',
          content: <<~PROMPT
            You are a tool coordinator. Given a natural language request, identify which tools to call and with what parameters.

            Available tools:
            #{available_tools.map { |t| "- #{t[:name]}: #{t[:description]}" }.join("\n")}

            Request: "#{request}"

            Respond with a JSON array of tool calls:
            [{"tool": "tool_name", "parameters": {...}}, ...]

            If no tools match, respond with an empty array: []
          PROMPT
        }
      ],
      model: COORDINATOR_MODEL,
      max_tokens: 1000,
      temperature: 0.1,
      response_format: { type: 'json_object' }
    )

    begin
      parsed = JSON.parse(response.content)
      # Handle both array and object with "tools" key
      parsed.is_a?(Array) ? parsed : (parsed['tools'] || [])
    rescue JSON::ParserError
      nil
    end
  end

  def execute_tools(tool_plan)
    tool_plan.map do |call|
      tool_def = ToolDefinition.find_by(name: call['tool'])
      next nil unless tool_def

      execution = ToolExecution.create!(
        conversation: conversation,
        tool_definition: tool_def,
        request: call.to_json,
        parameters: call['parameters'],
        status: :pending
      )

      begin
        execution.mark_running!

        # Get handler and execute
        handler = tool_def.handler_class.constantize.new
        result = handler.execute(call['parameters'])

        execution.mark_completed!(result)
      rescue StandardError => e
        execution.mark_failed!(e.message)

        # Log error for Error Handler
        ConversationError.create!(
          conversation: conversation,
          source: 'tool_coordinator',
          error_type: e.class.name,
          error_message: e.message,
          context: { tool: call['tool'], parameters: call['parameters'] },
          handled: false
        )
      end

      execution
    end.compact
  end

  def synthesize_results(original_request, executions)
    results_summary = executions.map do |exec|
      if exec.completed?
        "#{exec.tool_definition.name}: #{exec.result.to_json}"
      else
        "#{exec.tool_definition.name}: FAILED - #{exec.error_message}"
      end
    end.join("\n")

    client = OpenRouter::Client.new
    response = client.complete(
      [
        {
          role: 'user',
          content: <<~PROMPT
            You are helping translate tool results into natural language.

            Original request: "#{original_request}"

            Tool results:
            #{results_summary}

            Provide a brief, natural language summary of what happened.
            If there were failures, explain gracefully.
            Keep it conversational and concise.
          PROMPT
        }
      ],
      model: COORDINATOR_MODEL,
      max_tokens: 500,
      temperature: 0.7
    )

    response.content
  end
end
