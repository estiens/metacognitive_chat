# frozen_string_literal: true

class Message < ApplicationRecord
  belongs_to :conversation
  has_many :meta_analyses, dependent: :destroy
  has_one :original_query, class_name: 'MultiPerspectiveQuery', foreign_key: 'original_message_id'

  validates :role, presence: true, inclusion: { in: %w[system user assistant tool] }
  validates :content, presence: true, unless: :streaming_assistant?

  # Assistant messages can be created with empty content for streaming
  def streaming_assistant?
    role == 'assistant' && content.blank?
  end

  after_create :update_conversation_token_count
  after_create :trigger_meta_loops

  scope :chronological, -> { order(:created_at) }
  scope :user_messages, -> { where(role: 'user') }
  scope :assistant_messages, -> { where(role: 'assistant') }
  scope :not_superseded, -> { where("metadata->>'superseded' IS NULL OR metadata->>'superseded' != 'true'") }

  def estimate_tokens
    # Rough estimate: ~4 characters per token for English
    (content.to_s.length / 4.0).ceil
  end

  def compress!(compressed_text)
    update!(
      compressed_content: compressed_text,
      metadata: (metadata || {}).merge(
        original_token_count: token_count,
        compressed_at: Time.current
      )
    )
  end

  def highlight!
    update!(highlighted: true)
  end

  private

  def update_conversation_token_count
    # Set token count if not already set, using update_column to avoid callbacks
    update_column(:token_count, estimate_tokens) if token_count.nil?
    conversation.update_token_count!
  end

  def trigger_meta_loops
    return unless conversation.user&.preferences&.dig('enable_meta_loops')

    MetaLoopTriggerJob.perform_later(conversation.id) if conversation.persisted?
  end
end
