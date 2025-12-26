# frozen_string_literal: true

class AgentInteraction < ApplicationRecord
  belongs_to :conversation
  belongs_to :from_agent, class_name: 'Agent'
  belongs_to :to_agent, class_name: 'Agent'
  belongs_to :triggered_by_message, class_name: 'Message', optional: true
  belongs_to :tool_run, optional: true

  enum :interaction_type, { note: 0, prompt_adjustment: 1, context_injection: 2, evaluation: 3, revision_request: 4 }

  validates :content, presence: true

  scope :pending, -> { where(applied: false) }
  scope :applied, -> { where(applied: true) }
  scope :recent, -> { order(created_at: :desc) }

  # Apply this interaction
  def apply!
    return if applied?

    case interaction_type.to_sym
    when :prompt_adjustment
      to_agent.update!(active_system_prompt: content)
    when :note
      # Notes are applied by being included in the agent's effective prompt
    when :context_injection
      # Context injections are handled by the message builder
    end

    update!(applied: true, applied_at: Time.current)
  end
end
