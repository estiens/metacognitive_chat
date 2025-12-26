# frozen_string_literal: true

class Agent < ApplicationRecord
  belongs_to :conversation
  has_many :tool_runs, dependent: :destroy
  has_many :prompt_versions, dependent: :destroy
  has_many :outgoing_interactions, class_name: 'AgentInteraction', foreign_key: :from_agent_id, dependent: :destroy
  has_many :incoming_interactions, class_name: 'AgentInteraction', foreign_key: :to_agent_id, dependent: :destroy
  has_many :prompt_changes_made, class_name: 'PromptVersion', foreign_key: :changed_by_agent_id

  enum :role, { director: 0, actor: 1, critic: 2, synthesizer: 3, custom: 4 }

  validates :name, presence: true, uniqueness: { scope: :conversation_id }
  validates :model_id, presence: true

  before_create :set_active_prompt

  scope :enabled, -> { where(enabled: true) }
  scope :by_priority, -> { order(priority: :desc) }

  # Config defaults - stored in config jsonb column
  # config: {
  #   temperature: 0.7,
  #   max_tokens: 4000,
  #   trigger_interval: 5,        # Run every N messages (for directors)
  #   trigger_on_keywords: [],    # Keywords that force immediate trigger
  #   use_responses_api: false,   # Use Responses API instead of Chat Completions
  #   reasoning_effort: "medium"  # For Responses API reasoning
  # }

  # Get trigger interval (how often director runs)
  def trigger_interval
    config['trigger_interval'] || 5
  end

  # Should this director run based on message count?
  def should_trigger?(message_count)
    return false unless director? && enabled?
    return false if trigger_interval.zero? # 0 means manual only

    message_count.positive? && (message_count % trigger_interval).zero?
  end

  # Check for keyword triggers
  def keyword_triggered?(content)
    keywords = config['trigger_on_keywords'] || []
    return false if keywords.empty?

    keywords.any? { |kw| content.downcase.include?(kw.downcase) }
  end

  # Whether to use Responses API (with reasoning) or Chat Completions (with streaming)
  def use_responses_api?
    config['use_responses_api'] == true
  end

  def reasoning_effort
    config['reasoning_effort'] || 'medium'
  end

  # Get tools as OpenRouter::Tool objects
  def openrouter_tools
    return [] if available_tools.blank?

    ToolDefinition.where(name: available_tools, enabled: true).map(&:to_openrouter_tool)
  end

  # Get the effective system prompt (with any injected notes)
  def effective_system_prompt
    notes = pending_notes.map(&:content).join("\n\n")
    return active_system_prompt if notes.blank?

    "#{active_system_prompt}\n\n---\nDirector Notes:\n#{notes}"
  end

  # Get unprocessed notes from other agents
  def pending_notes
    incoming_interactions.where(applied: false, interaction_type: :note)
  end

  # Mark notes as applied
  def apply_notes!
    pending_notes.update_all(applied: true, applied_at: Time.current)
  end

  # Update prompt and create version history
  def update_prompt!(new_prompt, changed_by: nil, reason: nil, tool_run: nil)
    transaction do
      prompt_versions.create!(
        prompt_text: active_system_prompt || base_system_prompt,
        version: (prompt_versions.maximum(:version) || 0) + 1,
        changed_by_agent: changed_by,
        tool_run: tool_run,
        change_reason: reason
      )
      update!(active_system_prompt: new_prompt)
    end
  end

  # Reset to base prompt
  def reset_prompt!
    update!(active_system_prompt: base_system_prompt)
  end

  # Update config values
  def update_config!(new_values)
    update!(config: config.merge(new_values))
  end

  private

  def set_active_prompt
    self.active_system_prompt ||= base_system_prompt
  end
end
