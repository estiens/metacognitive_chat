# frozen_string_literal: true

# Adjunct - LLM observer/injector for meta-cognitive processing
#
# Behavior modes:
#   - observer: Watches conversation, stores output, doesn't modify context (non-blocking)
#   - injector: Watches conversation, can inject content into context (blocking)
#
# Observers can use tools (silent workers) to do external work.
#
# Types:
#   - archivist: Extracts facts, decisions, entities for long-term memory
#   - analyst: Tracks sentiment, topics, patterns
#   - tagger: Generates tags/categories
#   - summarizer: Creates running summaries
#   - extractor: Pulls structured data (dates, names, action items)
#   - memory_retriever: Retrieves relevant memories to inject (injector)
#   - fact_checker: Verifies claims and injects corrections (injector)
#   - custom: User-defined prompt and schema
#
class Adjunct < ApplicationRecord
  include Primitive

  belongs_to :conversation
  has_many :outputs, class_name: 'AdjunctOutput', dependent: :destroy

  # Behavior modes
  BEHAVIOR_MODES = %w[observer injector].freeze

  # Tools available to observers (silent workers)
  AVAILABLE_TOOLS = %w[
    store_to_vector_db
    store_to_notion
    notify_webhook
    sync_to_external
    log_analytics
  ].freeze

  # Primitive interface
  def primitive_type
    # Injectors are blocking, observers are not
    if injector?
      :injector
    elsif Primitive::DEFAULTS.key?(adjunct_type&.to_sym)
      adjunct_type.to_sym
    else
      :adjunct
    end
  end

  # Preset types with default prompts, schemas, and behavior
  TYPES = {
    # --- Observers (non-blocking, fire-and-forget) ---
    archivist: {
      behavior: :observer,
      tools: [:store_to_vector_db],
      prompt: <<~PROMPT,
        You are an archivist. Extract and preserve key information from this conversation.

        Identify:
        - Key facts and decisions made
        - Important entities (people, places, concepts)
        - Commitments or action items
        - Any corrections or clarifications

        Return structured data that can be stored for long-term reference.
      PROMPT
      schema: {
        facts: { type: 'array', items: { type: 'string' } },
        entities: { type: 'array',
                    items: { type: 'object',
                             properties: { name: { type: 'string' }, type: { type: 'string' },
                                           context: { type: 'string' } } } },
        action_items: { type: 'array', items: { type: 'string' } },
        corrections: { type: 'array', items: { type: 'string' } }
      }
    },
    analyst: {
      behavior: :observer,
      tools: [:log_analytics],
      prompt: <<~PROMPT,
        You are a conversation analyst. Analyze the dynamics and patterns in this conversation.

        Assess:
        - Overall sentiment (positive/neutral/negative)
        - Topic coherence (is the conversation staying on track?)
        - Engagement level (is the user engaged or losing interest?)
        - Any concerning patterns (frustration, confusion, going in circles)
      PROMPT
      schema: {
        sentiment: { type: 'string', enum: %w[positive neutral negative] },
        topic_coherence: { type: 'number', minimum: 0, maximum: 1 },
        engagement_level: { type: 'string', enum: %w[high medium low] },
        concerns: { type: 'array', items: { type: 'string' } },
        notes: { type: 'string' }
      }
    },
    tagger: {
      behavior: :observer,
      tools: [],
      prompt: <<~PROMPT,
        You are a tagger. Generate relevant tags and categories for this conversation.

        Provide:
        - Primary topic/category
        - Secondary topics
        - Relevant tags (keywords)
        - Suggested folder/archive location
      PROMPT
      schema: {
        primary_topic: { type: 'string' },
        secondary_topics: { type: 'array', items: { type: 'string' } },
        tags: { type: 'array', items: { type: 'string' } },
        suggested_folder: { type: 'string' }
      }
    },
    summarizer: {
      behavior: :observer,
      tools: [:store_to_notion],
      prompt: <<~PROMPT,
        You are a summarizer. Create a concise summary of this conversation segment.

        Provide:
        - One-line summary
        - Key points (3-5 bullets)
        - Current state/status
        - What's likely to come next
      PROMPT
      schema: {
        one_liner: { type: 'string' },
        key_points: { type: 'array', items: { type: 'string' } },
        current_state: { type: 'string' },
        likely_next: { type: 'string' }
      }
    },
    extractor: {
      behavior: :observer,
      tools: [:sync_to_external],
      prompt: <<~PROMPT,
        You are a data extractor. Pull structured data from this conversation.

        Extract:
        - Dates and times mentioned
        - Names of people
        - Places/locations
        - Numbers and quantities
        - URLs or references
      PROMPT
      schema: {
        dates: { type: 'array',
                 items: { type: 'object', properties: { value: { type: 'string' }, context: { type: 'string' } } } },
        people: { type: 'array', items: { type: 'string' } },
        places: { type: 'array', items: { type: 'string' } },
        numbers: { type: 'array',
                   items: { type: 'object', properties: { value: { type: 'string' }, context: { type: 'string' } } } },
        references: { type: 'array', items: { type: 'string' } }
      }
    },

    # --- Injectors (blocking, modify context) ---
    memory_retriever: {
      behavior: :injector,
      tools: [],
      prompt: <<~PROMPT,
        You are a memory retriever. Based on the current conversation, identify what relevant#{' '}
        information from past conversations or stored memories should be injected into context.

        Return:
        - Relevant memories to inject
        - Why they're relevant
        - Suggested injection format
      PROMPT
      schema: {
        memories_to_inject: { type: 'array', items: { type: 'string' } },
        relevance_reasons: { type: 'array', items: { type: 'string' } },
        injection_format: { type: 'string', enum: %w[inline system_note context_block] }
      }
    },
    fact_checker: {
      behavior: :injector,
      tools: [],
      prompt: <<~PROMPT,
        You are a fact checker. Review the conversation for claims that may need verification.
        If you find inaccuracies or claims that need correction, prepare an injection.

        Return:
        - Claims that need attention
        - Corrections or clarifications to inject
        - Confidence level
      PROMPT
      schema: {
        claims_reviewed: { type: 'array', items: { type: 'string' } },
        corrections: { type: 'array',
                       items: { type: 'object',
                                properties: { claim: { type: 'string' }, correction: { type: 'string' } } } },
        confidence: { type: 'string', enum: %w[high medium low] },
        should_inject: { type: 'boolean' }
      }
    }
  }.freeze

  validates :name, presence: true
  validates :adjunct_type, presence: true
  validates :trigger_interval, numericality: { greater_than: 0 }
  validates :behavior_mode, inclusion: { in: BEHAVIOR_MODES }, allow_nil: true

  scope :enabled, -> { where(enabled: true) }
  scope :observers, -> { where(behavior_mode: 'observer') }
  scope :injectors, -> { where(behavior_mode: 'injector') }

  # Behavior checks
  def observer?
    behavior_mode == 'observer' || effective_behavior == :observer
  end

  def injector?
    behavior_mode == 'injector' || effective_behavior == :injector
  end

  def effective_behavior
    return behavior_mode.to_sym if behavior_mode.present?

    TYPES.dig(adjunct_type&.to_sym, :behavior) || :observer
  end

  # Tools available to this adjunct
  def available_tools
    custom_tools = config&.dig('tools') || []
    preset_tools = TYPES.dig(adjunct_type&.to_sym, :tools) || []
    (custom_tools + preset_tools).uniq.map(&:to_sym)
  end

  def has_tools?
    available_tools.any?
  end

  # Check if this adjunct should run at the current turn
  def should_trigger?(turn_count)
    return false unless enabled?
    return false if trigger_interval.zero?

    (turn_count % trigger_interval).zero?
  end

  # Get the last turn this adjunct ran
  def last_run_turn
    outputs.maximum(:triggered_at_turn) || 0
  end

  # Get effective prompt (custom or preset)
  def effective_prompt
    if adjunct_type == 'custom'
      prompt
    else
      TYPES.dig(adjunct_type.to_sym, :prompt) || prompt
    end
  end

  # Get effective schema (custom or preset)
  def effective_schema
    if adjunct_type == 'custom'
      output_schema
    else
      TYPES.dig(adjunct_type.to_sym, :schema) || output_schema
    end
  end

  # Create from preset type
  def self.create_preset(conversation:, type:, interval: 10, model: nil)
    preset = TYPES[type.to_sym]
    raise ArgumentError, "Unknown adjunct type: #{type}" unless preset

    create!(
      conversation: conversation,
      name: type.to_s.titleize,
      adjunct_type: type.to_s,
      behavior_mode: preset[:behavior].to_s,
      prompt: preset[:prompt],
      output_schema: preset[:schema],
      trigger_interval: interval,
      model_id: model || 'anthropic/claude-3-haiku',
      enabled: true
    )
  end

  # Create an observer with tool access
  def self.create_observer(conversation:, name:, prompt:, schema: nil, tools: [], interval: 10, model: nil)
    create!(
      conversation: conversation,
      name: name,
      adjunct_type: 'custom',
      behavior_mode: 'observer',
      prompt: prompt,
      output_schema: schema,
      config: { tools: tools },
      trigger_interval: interval,
      model_id: model || 'anthropic/claude-3-haiku',
      enabled: true
    )
  end

  # Create an injector
  def self.create_injector(conversation:, name:, prompt:, schema: nil, interval: 5, model: nil)
    create!(
      conversation: conversation,
      name: name,
      adjunct_type: 'custom',
      behavior_mode: 'injector',
      prompt: prompt,
      output_schema: schema,
      trigger_interval: interval,
      model_id: model || 'anthropic/claude-3-haiku',
      enabled: true
    )
  end
end
