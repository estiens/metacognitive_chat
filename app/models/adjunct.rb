# frozen_string_literal: true

# Adjunct - LLM observer/injector for meta-cognitive processing
#
# Behavior modes:
#   - observer: Watches conversation, stores output, doesn't modify context (non-blocking)
#   - injector: Watches conversation, can inject content into context (blocking)
#
# Observers can use tools (silent workers) to do external work.
#
# Types are defined in config/adjunct_types.yml:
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

  # Delegate type lookups to AdjunctTypes module (loaded from config/adjunct_types.yml)
  def self.types
    AdjunctTypes.all
  end

  # Backward compatibility - TYPES constant now delegates to YAML config
  def self.const_missing(name)
    return AdjunctTypes.all if name == :TYPES

    super
  end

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

    AdjunctTypes.behavior_for(adjunct_type) || :observer
  end

  # Tools available to this adjunct
  def available_tools
    custom_tools = config&.dig('tools') || []
    preset_tools = AdjunctTypes.tools_for(adjunct_type)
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
      AdjunctTypes.prompt_for(adjunct_type) || prompt
    end
  end

  # Get effective schema (custom or preset)
  def effective_schema
    if adjunct_type == 'custom'
      output_schema
    else
      AdjunctTypes.schema_for(adjunct_type) || output_schema
    end
  end

  # Create from preset type
  def self.create_preset(conversation:, type:, interval: 10, model: nil)
    preset = AdjunctTypes.get(type)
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
