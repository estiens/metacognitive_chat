# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include TurboNativeAuthentication

  layout 'application'

  before_action :authenticate_user!, unless: :api_controller?
  before_action :configure_permitted_parameters, if: :devise_controller?
  before_action :check_onboarding, unless: :api_controller?
  before_action :load_conversations_for_sidebar, unless: :api_controller?

  protected

  # Allow name field for Devise sign up/account update
  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:name])
    devise_parameter_sanitizer.permit(:account_update, keys: [:name])
  end

  private

  # Check if this is an API controller
  def api_controller?
    self.class.module_parent == Api::V1
  end

  # Redirect new users to onboarding
  def check_onboarding
    return unless user_signed_in?
    return if devise_controller?
    return if controller_name == 'onboarding'

    redirect_to onboarding_path unless current_user.onboarding_completed?
  end

  # Load conversations for sidebar navigation
  def load_conversations_for_sidebar
    return unless user_signed_in?

    @conversations = current_user.conversations.order(updated_at: :desc)
  end
end
