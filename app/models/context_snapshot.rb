# frozen_string_literal: true

class ContextSnapshot < ApplicationRecord
  belongs_to :conversation

  enum :status, { processing: 0, completed: 1, failed: 2 }

  validates :compressed_context, presence: true, if: :completed?

  scope :recent, -> { order(created_at: :desc) }

  # Alias for convenience
  alias_attribute :content, :compressed_context

  # The content contains:
  # - Compressed history from director
  # - Any steering notes
  # - Formatted as a context preamble for the actor

  def mark_completed!(content, metadata = {})
    update!(
      status: :completed,
      compressed_context: content,
      key_points: metadata,
      completed_at: Time.current
    )
  end

  def mark_failed!(error)
    update!(
      status: :failed,
      key_points: (key_points || []) + ["Error: #{error}"],
      completed_at: Time.current
    )
  end
end
