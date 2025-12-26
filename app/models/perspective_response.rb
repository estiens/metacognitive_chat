# frozen_string_literal: true

class PerspectiveResponse < ApplicationRecord
  belongs_to :multi_perspective_query
  belongs_to :llm_config, optional: true

  validates :response_text, presence: true

  after_initialize :set_defaults, if: :new_record?

  def set_defaults
    self.metadata ||= {}
  end

  def model_name
    llm_config&.name || metadata&.dig('model') || 'Unknown'
  end

  def token_count
    metadata&.dig('token_count') || (response_text.to_s.length / 4.0).ceil
  end
end
