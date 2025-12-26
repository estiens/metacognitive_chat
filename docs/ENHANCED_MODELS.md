# Enhanced Data Models for Agent-Based Orchestration

## Core Concept: Director/Actor Pattern with Tool Execution

The meta-LLM acts as a **Director** that can use tools to:
1. Adjust the Actor's system prompt mid-conversation
2. Inject context or notes
3. Compress/summarize conversation history
4. Request revisions or give feedback

**Key insight**: OpenRouter supports **parallel tool calls** and **streaming with tools**, so the Director can call multiple tools (e.g., compress_context + inject_context) in a single request.

## Model Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                          Conversation                                │
│  - Has many Agents (director, actors, etc.)                         │
│  - Has many Messages                                                │
│  - Has many AgentInteractions (notes between agents)                │
└─────────────────────────────────────────────────────────────────────┘
                                    │
          ┌─────────────────────────┼─────────────────────────┐
          ▼                         ▼                         ▼
    ┌─────────┐              ┌──────────┐           ┌─────────────────┐
    │  Agent  │              │ Message  │           │AgentInteraction │
    └─────────┘              └──────────┘           └─────────────────┘
          │                         │                         │
          ▼                         │                         │
    ┌───────────┐                   │                         │
    │PromptVer- │                   │                         │
    │   sion    │                   │                         │
    └───────────┘                   │                         │
          │                         ▼                         │
          │              ┌───────────────────┐                │
          └─────────────▶│     ToolRun       │◀───────────────┘
                         │ - tool_definition │
                         │ - input/output    │
                         │ - status          │
                         └───────────────────┘
                                    │
                                    ▼
                         ┌───────────────────┐
                         │  ToolDefinition   │
                         │ - name, schema    │
                         │ - handler_class   │
                         └───────────────────┘
```

## New/Enhanced Models

### Agent
Represents an LLM participant in the conversation with a specific role.

```ruby
# db/migrate/xxx_create_agents.rb
create_table :agents do |t|
  t.references :conversation, null: false, foreign_key: true
  t.string :name, null: false
  t.integer :role, default: 0  # enum: director, actor, critic, synthesizer, custom
  t.string :model_id, null: false  # e.g., "anthropic/claude-3.5-sonnet"
  t.text :base_system_prompt
  t.text :active_system_prompt  # current prompt (may be modified by director)
  t.jsonb :config, default: {}  # temperature, max_tokens, etc.
  t.jsonb :available_tools, default: []  # tool names this agent can use
  t.boolean :enabled, default: true
  t.integer :priority, default: 0
  t.timestamps
end
```

### AgentInteraction
Communication between agents (director giving notes to actor).

```ruby
# db/migrate/xxx_create_agent_interactions.rb
create_table :agent_interactions do |t|
  t.references :conversation, null: false, foreign_key: true
  t.references :from_agent, null: false, foreign_key: { to_table: :agents }
  t.references :to_agent, null: false, foreign_key: { to_table: :agents }
  t.references :triggered_by_message, foreign_key: { to_table: :messages }
  t.references :tool_run, foreign_key: true
  t.integer :interaction_type, default: 0  # enum: note, prompt_adjustment, context_injection, evaluation
  t.text :content
  t.jsonb :metadata, default: {}
  t.boolean :applied, default: false
  t.datetime :applied_at
  t.timestamps
end
```

### ToolDefinition
Defines tools that agents can use (leveraging open_router_enhanced schemas).

```ruby
# db/migrate/xxx_create_tool_definitions.rb
create_table :tool_definitions do |t|
  t.string :name, null: false, index: { unique: true }
  t.text :description
  t.jsonb :parameters_schema, null: false  # OpenRouter-compatible JSON schema
  t.string :handler_class  # Ruby class that executes the tool
  t.integer :category, default: 0  # enum: orchestration, analysis, external, custom
  t.boolean :is_system, default: false
  t.boolean :enabled, default: true
  t.timestamps
end
```

### ToolRun
Records each tool execution by an agent.

```ruby
# db/migrate/xxx_create_tool_runs.rb
create_table :tool_runs do |t|
  t.references :agent, null: false, foreign_key: true
  t.references :tool_definition, null: false, foreign_key: true
  t.references :conversation, null: false, foreign_key: true
  t.references :triggered_by_message, foreign_key: { to_table: :messages }
  t.string :call_id  # OpenRouter's call_id for tracking
  t.jsonb :input, default: {}
  t.jsonb :output, default: {}
  t.integer :status, default: 0  # enum: pending, running, completed, failed
  t.text :error
  t.datetime :started_at
  t.datetime :completed_at
  t.integer :duration_ms
  t.timestamps
end
```

### PromptVersion
Track prompt changes over time (for director adjustments).

```ruby
# db/migrate/xxx_create_prompt_versions.rb
create_table :prompt_versions do |t|
  t.references :agent, null: false, foreign_key: true
  t.references :changed_by_agent, foreign_key: { to_table: :agents }
  t.references :tool_run, foreign_key: true
  t.text :prompt_text, null: false
  t.integer :version, null: false
  t.text :change_reason
  t.jsonb :metadata, default: {}
  t.timestamps
end
add_index :prompt_versions, [:agent_id, :version], unique: true
```

## Built-in Tool Definitions

### Orchestration Tools (for Directors)

```ruby
# app/models/tool_definition.rb
SYSTEM_TOOLS = {
  adjust_system_prompt: {
    description: "Modify the system prompt of a target agent to steer the conversation",
    parameters_schema: {
      type: "object",
      properties: {
        target_agent_name: { type: "string", description: "Name of the agent to modify" },
        new_prompt: { type: "string", description: "The new system prompt text" },
        reason: { type: "string", description: "Why this change is being made" }
      },
      required: ["target_agent_name", "new_prompt", "reason"]
    },
    handler_class: "Tools::AdjustSystemPromptHandler",
    category: :orchestration
  },

  inject_context: {
    description: "Add context or information to the conversation for the actor",
    parameters_schema: {
      type: "object",
      properties: {
        content: { type: "string", description: "The context to inject" },
        position: { 
          type: "string", 
          enum: ["before_last_message", "after_system_prompt", "as_summary"],
          description: "Where to inject the context"
        },
        visibility: {
          type: "string",
          enum: ["actor_only", "all_agents", "user_visible"],
          default: "actor_only"
        }
      },
      required: ["content", "position"]
    },
    handler_class: "Tools::InjectContextHandler",
    category: :orchestration
  },

  give_note: {
    description: "Send a note or instruction to another agent",
    parameters_schema: {
      type: "object",
      properties: {
        target_agent_name: { type: "string", description: "Name of the agent to send note to" },
        note_type: { 
          type: "string", 
          enum: ["guidance", "correction", "emphasis", "constraint"],
          description: "Type of note"
        },
        content: { type: "string", description: "The note content" }
      },
      required: ["target_agent_name", "note_type", "content"]
    },
    handler_class: "Tools::GiveNoteHandler",
    category: :orchestration
  },

  request_revision: {
    description: "Ask an agent to revise their last response",
    parameters_schema: {
      type: "object",
      properties: {
        target_agent_name: { type: "string", description: "Name of the agent" },
        feedback: { type: "string", description: "What to improve" },
        aspects: { 
          type: "array", 
          items: { type: "string" },
          description: "Specific aspects to revise"
        }
      },
      required: ["target_agent_name", "feedback"]
    },
    handler_class: "Tools::RequestRevisionHandler",
    category: :orchestration
  },

  compress_context: {
    description: "Compress or summarize the conversation context",
    parameters_schema: {
      type: "object",
      properties: {
        strategy: { 
          type: "string", 
          enum: ["summarize", "extract_key_points", "progressive", "selective"],
          description: "Compression strategy"
        },
        max_tokens: { type: "integer", description: "Target token count" },
        preserve_recent: { type: "integer", default: 5, description: "Number of recent messages to keep verbatim" }
      },
      required: ["strategy"]
    },
    handler_class: "Tools::CompressContextHandler",
    category: :orchestration
  },

  evaluate_response: {
    description: "Evaluate a response against quality criteria",
    parameters_schema: {
      type: "object",
      properties: {
        message_id: { type: "integer", description: "ID of the message to evaluate" },
        criteria: { 
          type: "array", 
          items: { type: "string" },
          description: "Evaluation criteria"
        }
      },
      required: ["message_id", "criteria"]
    },
    handler_class: "Tools::EvaluateResponseHandler",
    category: :analysis
  }
}
```

## Tool Handler Interface

```ruby
# app/services/tools/base_handler.rb
module Tools
  class BaseHandler
    attr_reader :tool_run, :conversation, :agent

    def initialize(tool_run)
      @tool_run = tool_run
      @conversation = tool_run.conversation
      @agent = tool_run.agent
    end

    def execute
      raise NotImplementedError
    end

    protected

    def input
      tool_run.input.with_indifferent_access
    end

    def succeed(output)
      tool_run.update!(
        status: :completed,
        output: output,
        completed_at: Time.current,
        duration_ms: ((Time.current - tool_run.started_at) * 1000).to_i
      )
      output
    end

    def fail(error_message)
      tool_run.update!(
        status: :failed,
        error: error_message,
        completed_at: Time.current
      )
      { error: error_message }
    end
  end
end

# app/services/tools/adjust_system_prompt_handler.rb
module Tools
  class AdjustSystemPromptHandler < BaseHandler
    def execute
      target = conversation.agents.find_by!(name: input[:target_agent_name])
      
      # Create version history
      target.prompt_versions.create!(
        prompt_text: target.active_system_prompt,
        version: target.prompt_versions.count + 1,
        changed_by_agent: agent,
        tool_run: tool_run,
        change_reason: input[:reason]
      )
      
      # Update the prompt
      target.update!(active_system_prompt: input[:new_prompt])
      
      # Create interaction record
      AgentInteraction.create!(
        conversation: conversation,
        from_agent: agent,
        to_agent: target,
        tool_run: tool_run,
        interaction_type: :prompt_adjustment,
        content: input[:new_prompt],
        metadata: { reason: input[:reason] },
        applied: true,
        applied_at: Time.current
      )
      
      succeed({ 
        success: true, 
        message: "Updated #{target.name}'s system prompt",
        new_prompt_preview: input[:new_prompt].truncate(100)
      })
    end
  end
end
```

## Director Service with Parallel Tool Execution

```ruby
# app/services/director_orchestrator.rb
class DirectorOrchestrator
  def initialize(conversation)
    @conversation = conversation
    @director = conversation.agents.find_by!(role: :director)
    @client = OpenRouter::Client.new
  end

  def analyze_and_act(trigger_message: nil)
    return unless @director.enabled?

    # Build director's view of the conversation
    messages = build_director_messages(trigger_message)
    
    # Get available tools for director
    tools = @director.available_tools.map do |tool_name|
      ToolDefinition.find_by!(name: tool_name).to_openrouter_tool
    end

    # Call director with tools
    response = @client.complete(
      messages,
      model: @director.model_id,
      tools: tools,
      tool_choice: "auto",
      **@director.config.symbolize_keys
    )

    # Execute all tool calls (may be parallel from OpenRouter)
    if response.has_tool_calls?
      response.tool_calls.each do |tool_call|
        execute_tool_call(tool_call, trigger_message)
      end
    end

    response
  end

  private

  def execute_tool_call(tool_call, trigger_message)
    tool_def = ToolDefinition.find_by!(name: tool_call.name)
    
    # Create tool run record
    tool_run = ToolRun.create!(
      agent: @director,
      tool_definition: tool_def,
      conversation: @conversation,
      triggered_by_message: trigger_message,
      call_id: tool_call.id,
      input: tool_call.arguments,
      status: :running,
      started_at: Time.current
    )

    # Execute handler
    handler = tool_def.handler_class.constantize.new(tool_run)
    handler.execute
  rescue => e
    tool_run&.update!(status: :failed, error: e.message)
    Rails.logger.error("Tool execution failed: #{e.message}")
  end

  def build_director_messages(trigger_message)
    [
      { role: "system", content: @director.active_system_prompt },
      { role: "user", content: build_analysis_prompt(trigger_message) }
    ]
  end

  def build_analysis_prompt(trigger_message)
    recent_messages = @conversation.messages.order(created_at: :desc).limit(10)
    
    <<~PROMPT
      Analyze this conversation and decide if any interventions are needed.
      
      Recent conversation:
      #{recent_messages.reverse.map { |m| "#{m.role}: #{m.content}" }.join("\n")}
      
      #{trigger_message ? "Latest message: #{trigger_message.content}" : ""}
      
      Consider:
      1. Is the conversation staying on track?
      2. Does the actor need guidance or corrections?
      3. Should the context be compressed?
      4. Are there quality issues to address?
      
      Use your tools if intervention is needed. You can call multiple tools.
    PROMPT
  end
end
```

## Preset Agent Configurations

```ruby
# db/seeds.rb or app/models/agent_config.rb
AGENT_PRESETS = {
  steering_director: {
    name: "Steering Director",
    role: :director,
    model_id: "anthropic/claude-3-haiku",
    base_system_prompt: <<~PROMPT,
      You are a conversation director. Your job is to monitor the conversation 
      and use your tools to keep it productive and on-track.
      
      You can:
      - Adjust the actor's system prompt if they're drifting
      - Give notes for guidance or correction
      - Inject context when needed
      - Request revisions if quality is poor
      
      Be judicious - only intervene when truly needed.
    PROMPT
    available_tools: %w[adjust_system_prompt give_note inject_context request_revision],
    config: { temperature: 0.3, max_tokens: 1000 }
  },

  context_manager: {
    name: "Context Manager",
    role: :director,
    model_id: "openai/gpt-4o-mini",
    base_system_prompt: <<~PROMPT,
      You manage conversation context. Monitor token usage and compress 
      when needed while preserving important information.
    PROMPT
    available_tools: %w[compress_context inject_context],
    config: { temperature: 0.2, max_tokens: 500 }
  },

  quality_critic: {
    name: "Quality Critic",
    role: :critic,
    model_id: "anthropic/claude-3-haiku",
    base_system_prompt: <<~PROMPT,
      You evaluate response quality. Check for accuracy, helpfulness, 
      clarity, and completeness. Request revisions when needed.
    PROMPT
    available_tools: %w[evaluate_response request_revision give_note],
    config: { temperature: 0.3, max_tokens: 800 }
  },

  main_actor: {
    name: "Main Actor",
    role: :actor,
    model_id: "anthropic/claude-3.5-sonnet",
    base_system_prompt: "You are a helpful assistant.",
    available_tools: [],  # Actor typically doesn't use orchestration tools
    config: { temperature: 0.7, max_tokens: 4000 }
  }
}
```

## Migration Path from Existing MetaLoop

```ruby
# The existing MetaLoop model can be converted to Agent + ToolDefinition:
# - steering loop → Director agent with steering tools
# - context_manager loop → Director agent with compress_context tool  
# - multi_perspective loop → Multiple Actor agents + Synthesizer agent
# - quality loop → Critic agent with evaluation tools

# Keep MetaLoop for backward compatibility, but mark as deprecated
class MetaLoop < ApplicationRecord
  # ... existing code ...
  
  def to_agent_config
    case loop_type.to_sym
    when :steering
      AGENT_PRESETS[:steering_director]
    when :context_manager
      AGENT_PRESETS[:context_manager]
    when :quality
      AGENT_PRESETS[:quality_critic]
    end
  end
end
```
