# frozen_string_literal: true

class User < ApplicationRecord
  has_many :conversations, dependent: :destroy

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true

  # Default preferences for new users
  after_initialize :set_default_preferences, if: :new_record?

  def set_default_preferences
    self.preferences ||= {
      default_model: 'anthropic/claude-3.5-sonnet',
      auto_compress_context: true,
      max_context_tokens: 8000,
      enable_meta_loops: true
    }
  end
end
