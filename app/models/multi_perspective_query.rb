# frozen_string_literal: true

class MultiPerspectiveQuery < ApplicationRecord
  belongs_to :conversation
  belongs_to :original_message, class_name: 'Message', optional: true
  has_many :perspective_responses, dependent: :destroy

  validates :query_text, presence: true
  validates :status, inclusion: { in: %w[pending processing completed failed] }

  after_initialize :set_defaults, if: :new_record?

  scope :pending, -> { where(status: 'pending') }
  scope :completed, -> { where(status: 'completed') }

  def set_defaults
    self.status ||= 'pending'
  end

  def complete!(synthesis_text)
    update!(synthesis: synthesis_text, status: 'completed')
  end

  def fail!(error_message = nil)
    update!(
      status: 'failed',
      synthesis: error_message || 'Query failed'
    )
  end

  def all_responses_received?
    perspective_responses.count >= expected_response_count
  end

  def expected_response_count
    conversation.meta_loops
                .find_by(loop_type: 'multi_perspective')
                &.config&.dig('models')&.count || 3
  end
end
