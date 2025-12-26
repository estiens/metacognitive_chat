# frozen_string_literal: true

class LlmConfig < ApplicationRecord
  has_many :perspective_responses, dependent: :nullify

  validates :name, presence: true, uniqueness: true
  validates :model_id, presence: true
  validates :provider, presence: true

  after_initialize :set_defaults, if: :new_record?

  scope :by_provider, ->(provider) { where(provider: provider) }
  scope :with_capability, ->(cap) { where('capabilities->? IS NOT NULL', cap) }

  PROVIDERS = %w[anthropic openai google meta mistral].freeze

  def set_defaults
    self.capabilities ||= {}
    self.default_params ||= {}
    self.cost_per_token ||= 0.0
    self.max_tokens ||= 4096
  end

  def supports?(capability)
    capabilities&.dig(capability.to_s) == true
  end

  def to_open_router_model
    model_id
  end
end
