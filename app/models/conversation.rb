# frozen_string_literal: true

# Conversation - Main conversation model
#
# Uses concerns for organization:
#   - ConversationContext: Context building for Actor/Director
#
class Conversation < ApplicationRecord
  include ConversationContext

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

  validates :title, presence: true

  # --- Settings Accessors ---
  # Config stored in settings jsonb

  def director_interval
    settings&.dig('director_interval') || 5
  end

  def recent_messages_count
    settings&.dig('recent_messages_count') || 5
  end

  def director_model
    settings&.dig('director_model') || 'anthropic/claude-3-haiku'
  end

  def actor_model
    settings&.dig('actor_model') || 'anthropic/claude-3.5-sonnet'
  end

  def steering_prompt
    settings&.dig('steering_prompt')
  end

  def sampling_params
    settings&.dig('sampling') || {}
  end

  def update_settings!(new_settings)
    update!(settings: (settings || {}).merge(new_settings))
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
end
