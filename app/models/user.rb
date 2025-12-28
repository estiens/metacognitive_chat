# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :conversations, dependent: :destroy

  # User roles
  enum :role, { regular: 0, admin: 1 }

  # Devise handles email validation via :validatable
  validates :name, presence: true

  # Default preferences for new users
  after_initialize :set_default_preferences, if: :new_record?

  def set_default_preferences
    defaults = {
      'default_model' => ModelsConfig.default_actor_model,
      'default_director_model' => ModelsConfig.default_director_model,
      'default_chat_type' => 'director',
      'parallel_models_preset' => 'qualitative_quantitative',
      'auto_compress_context' => true,
      'max_context_tokens' => 8000,
      'enable_meta_loops' => true,
      'onboarding_completed' => false
    }
    # Merge defaults with any existing preferences (existing values take precedence)
    self.preferences = defaults.merge(preferences || {})
  end

  def onboarding_completed?
    preferences&.dig('onboarding_completed') == true
  end
end
