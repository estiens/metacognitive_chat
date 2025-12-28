# frozen_string_literal: true

# Conversation - Main conversation model
#
# Uses concerns for organization:
#   - ConversationContext: Context building for Actor/Director
#
class Conversation < ApplicationRecord
  include ConversationContext

  # Conversation types
  CONVERSATION_TYPES = %w[director parallel].freeze

  belongs_to :user
  has_many :messages, dependent: :destroy
  has_many :context_snapshots, dependent: :destroy
  has_many :adjuncts, dependent: :destroy
  has_many :adjunct_outputs, dependent: :destroy
  has_many :tool_executions, dependent: :destroy
  has_many :conversation_errors, dependent: :destroy
  has_many :usage_logs, dependent: :destroy
  has_many :meta_loops, dependent: :destroy
  has_many :agents, dependent: :destroy
  has_one :circuit_breaker, dependent: :destroy

  # Validations
  validates :conversation_type, inclusion: { in: CONVERSATION_TYPES }

  # Title is optional - will be auto-generated after first exchange

  # --- Default Prompts ---
  DEFAULT_SYSTEM_PROMPT = <<~PROMPT
    You are a helpful, thoughtful AI assistant. You engage in natural conversation while being clear, accurate, and honest. When you're uncertain, you say so. You aim to be genuinely useful rather than just agreeable.
  PROMPT

  DEFAULT_STEERING_PROMPT = <<~PROMPT
    Focus on maintaining conversation coherence and helping the user achieve their goals. If the conversation drifts, gently guide it back to productive topics.
  PROMPT

  # --- Settings Accessors ---
  # Config stored in settings jsonb

  def director_interval = read_setting('director_interval', 5)
  def recent_messages_count = read_setting('recent_messages_count', 5)
  def director_model = read_setting('director_model', ModelsConfig.default_director_model)
  def actor_model = read_setting('actor_model', ModelsConfig.default_actor_model)
  def steering_prompt = read_setting('steering_prompt', DEFAULT_STEERING_PROMPT)
  def system_prompt_with_default = system_prompt.presence || DEFAULT_SYSTEM_PROMPT
  def sampling_params = read_setting('sampling', {})
  def parallel_models_preset = read_setting('parallel_models_preset', 'qualitative_quantitative')
  def parallel_custom_models = read_setting('parallel_custom_models', [])
  def parallel_model_prompts = read_setting('parallel_model_prompts', {})

  # Get system prompt for a specific model (for parallel chat with per-model overrides)
  def system_prompt_for_model(model_id)
    parallel_model_prompts[model_id].presence || system_prompt_with_default
  end

  # Conversation type predicates
  def director_chat? = conversation_type == 'director'
  def parallel_chat? = conversation_type == 'parallel'

  def update_settings!(new_settings)
    update!(settings: (settings || {}).merge(new_settings))
  end

  # Generate title after first user-assistant exchange (2 messages)
  def maybe_generate_title!
    return if title.present?
    return if messages.count < 2

    GenerateTitleJob.perform_async(id)
  end

  # --- Adjuncts ---

  def adjuncts_to_trigger
    adjuncts.enabled.select { |adj| adj.should_trigger?(turn_count) }
  end

  def add_adjunct(type, interval: 10, model: nil)
    Adjunct.create_preset(conversation: self, type: type, interval: interval, model: model)
  end

  # --- Adjunct Output Helpers ---

  def adjunct_outputs_for(type)
    adjunct_outputs.joins(:adjunct).where(adjuncts: { adjunct_type: type.to_s }).order(created_at: :desc)
  end

  def archived_facts
    adjunct_outputs_for(:archivist).flat_map { |o| o.output&.dig('facts') || [] }.uniq
  end

  def archived_entities
    adjunct_outputs_for(:archivist).flat_map { |o| o.output&.dig('entities') || [] }.uniq { |e| e['name'] }
  end

  def current_tags
    adjunct_outputs_for(:tagger).first&.output&.dig('tags') || []
  end

  def current_sentiment
    adjunct_outputs_for(:analyst).first&.output&.dig('sentiment')
  end

  # --- Token Count Management ---

  def update_token_count!
    self.token_count = messages.sum(:token_count)
    save! if token_count_changed?
  end

  # --- Facade Access ---

  def facade
    @facade ||= ConversationFacade.new(self)
  end

  # Delegate common operations to facade
  delegate :chat, :retry_last, :edit_message, :usage_summary, :status, to: :facade

  private

  def read_setting(key, default = nil)
    settings&.dig(key.to_s) || default
  end
end
