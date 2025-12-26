# frozen_string_literal: true

class ToolDefinition < ApplicationRecord
  has_many :tool_runs, dependent: :restrict_with_error
  has_many :tool_executions, dependent: :restrict_with_error

  enum :category, { orchestration: 0, analysis: 1, external: 2, custom: 3 }

  validates :name, presence: true, uniqueness: true
  validates :parameters_schema, presence: true

  scope :enabled, -> { where(enabled: true) }
  scope :system_tools, -> { where(is_system: true) }

  # Convert to OpenRouter::Tool format
  def to_openrouter_tool
    OpenRouter::Tool.from_hash({
                                 name: name,
                                 description: description,
                                 parameters: parameters_schema
                               })
  end

  # System tool definitions
  SYSTEM_TOOLS = {
    adjust_system_prompt: {
      description: 'Modify the system prompt of a target agent to steer the conversation',
      parameters_schema: {
        type: 'object',
        properties: {
          target_agent_name: { type: 'string', description: 'Name of the agent to modify' },
          new_prompt: { type: 'string', description: 'The new system prompt text' },
          reason: { type: 'string', description: 'Why this change is being made' }
        },
        required: %w[target_agent_name new_prompt reason]
      },
      handler_class: 'Tools::AdjustSystemPromptHandler',
      category: :orchestration
    },

    inject_context: {
      description: 'Add context or information to the conversation for the actor',
      parameters_schema: {
        type: 'object',
        properties: {
          content: { type: 'string', description: 'The context to inject' },
          position: {
            type: 'string',
            enum: %w[before_last_message after_system_prompt as_summary],
            description: 'Where to inject the context'
          },
          visibility: {
            type: 'string',
            enum: %w[actor_only all_agents user_visible],
            description: 'Who can see this context'
          }
        },
        required: %w[content position]
      },
      handler_class: 'Tools::InjectContextHandler',
      category: :orchestration
    },

    give_note: {
      description: 'Send a note or instruction to another agent',
      parameters_schema: {
        type: 'object',
        properties: {
          target_agent_name: { type: 'string', description: 'Name of the agent to send note to' },
          note_type: {
            type: 'string',
            enum: %w[guidance correction emphasis constraint],
            description: 'Type of note'
          },
          content: { type: 'string', description: 'The note content' }
        },
        required: %w[target_agent_name note_type content]
      },
      handler_class: 'Tools::GiveNoteHandler',
      category: :orchestration
    },

    request_revision: {
      description: 'Ask an agent to revise their last response',
      parameters_schema: {
        type: 'object',
        properties: {
          target_agent_name: { type: 'string', description: 'Name of the agent' },
          feedback: { type: 'string', description: 'What to improve' },
          aspects: {
            type: 'array',
            items: { type: 'string' },
            description: 'Specific aspects to revise'
          }
        },
        required: %w[target_agent_name feedback]
      },
      handler_class: 'Tools::RequestRevisionHandler',
      category: :orchestration
    },

    compress_context: {
      description: 'Compress or summarize the conversation context',
      parameters_schema: {
        type: 'object',
        properties: {
          strategy: {
            type: 'string',
            enum: %w[summarize extract_key_points progressive selective],
            description: 'Compression strategy'
          },
          max_tokens: { type: 'integer', description: 'Target token count' },
          preserve_recent: { type: 'integer', description: 'Number of recent messages to keep verbatim' }
        },
        required: ['strategy']
      },
      handler_class: 'Tools::CompressContextHandler',
      category: :orchestration
    },

    evaluate_response: {
      description: 'Evaluate a response against quality criteria',
      parameters_schema: {
        type: 'object',
        properties: {
          message_id: { type: 'integer', description: 'ID of the message to evaluate' },
          criteria: {
            type: 'array',
            items: { type: 'string' },
            description: 'Evaluation criteria'
          }
        },
        required: %w[message_id criteria]
      },
      handler_class: 'Tools::EvaluateResponseHandler',
      category: :analysis
    },

    analyze_trajectory: {
      description: 'Analyze conversation trajectory and suggest adjustments',
      parameters_schema: {
        type: 'object',
        properties: {
          lookback_messages: { type: 'integer', description: 'Number of messages to analyze' },
          goals: {
            type: 'array',
            items: { type: 'string' },
            description: 'Conversation goals to check against'
          }
        },
        required: ['goals']
      },
      handler_class: 'Tools::AnalyzeTrajectoryHandler',
      category: :analysis
    }
  }.freeze

  # Seed system tools
  def self.seed_system_tools!
    SYSTEM_TOOLS.each do |name, config|
      find_or_create_by!(name: name.to_s) do |tool|
        tool.description = config[:description]
        tool.parameters_schema = config[:parameters_schema]
        tool.handler_class = config[:handler_class]
        tool.category = config[:category]
        tool.is_system = true
        tool.enabled = true
      end
    end
  end
end
