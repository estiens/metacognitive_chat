# frozen_string_literal: true

# AdjunctOutput - Stores the output from an Adjunct run
#
# Each time an Adjunct processes the conversation, it creates an output record.
# These can be queried for long-term memory, analytics, etc.
#
class AdjunctOutput < ApplicationRecord
  belongs_to :adjunct
  belongs_to :conversation

  validates :triggered_at_turn, presence: true

  scope :recent, -> { order(created_at: :desc) }
  scope :for_type, ->(type) { joins(:adjunct).where(adjuncts: { adjunct_type: type }) }

  # Convenience accessors for common output fields
  def facts
    output&.dig('facts') || []
  end

  def entities
    output&.dig('entities') || []
  end

  def tags
    output&.dig('tags') || []
  end

  def summary
    output&.dig('one_liner') || output&.dig('summary')
  end

  def sentiment
    output&.dig('sentiment')
  end
end
