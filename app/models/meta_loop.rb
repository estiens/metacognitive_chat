# frozen_string_literal: true

class MetaLoop < ApplicationRecord
  belongs_to :conversation
  has_many :meta_analyses, dependent: :destroy

  validates :loop_type, presence: true, inclusion: { in: %w[steering context_manager multi_perspective quality] }
  validates :interval_messages, numericality: { greater_than: 0 }

  after_initialize :set_defaults, if: :new_record?

  scope :enabled, -> { where(enabled: true) }
  scope :by_type, ->(type) { where(loop_type: type) }

  LOOP_TYPES = {
    steering: {
      description: 'Adjusts system prompts to keep conversations on track',
      default_interval: 5,
      default_config: {
        goals: [],
        constraints: [],
        adjustment_model: 'anthropic/claude-3-haiku'
      }
    },
    context_manager: {
      description: 'Compresses and summarizes context to manage token limits',
      default_interval: 10,
      default_config: {
        max_context_tokens: 8000,
        compression_model: 'openai/gpt-4o-mini',
        highlight_key_facts: true,
        summarization_strategy: 'progressive'
      }
    },
    multi_perspective: {
      description: 'Queries multiple LLMs for diverse viewpoints',
      default_interval: 0, # On-demand by default
      default_config: {
        models: [
          'anthropic/claude-3.5-sonnet',
          'openai/gpt-4o',
          'google/gemini-pro'
        ],
        synthesis_model: 'anthropic/claude-3.5-sonnet'
      }
    },
    quality: {
      description: 'Evaluates and improves response quality',
      default_interval: 3,
      default_config: {
        evaluator_model: 'openai/gpt-4o-mini',
        criteria: %w[accuracy helpfulness clarity],
        auto_improve: false
      }
    }
  }.freeze

  def set_defaults
    self.enabled = true if enabled.nil?
    self.interval_messages ||= LOOP_TYPES.dig(loop_type&.to_sym, :default_interval) || 5
    self.config ||= LOOP_TYPES.dig(loop_type&.to_sym, :default_config) || {}
  end

  def due?
    return false unless enabled?

    messages_since = conversation.messages.where('created_at > ?', last_run_at || Time.at(0)).count
    messages_since >= interval_messages
  end

  def mark_run!
    update!(last_run_at: Time.current)
  end
end
