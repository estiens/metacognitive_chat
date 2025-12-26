# frozen_string_literal: true

# Base controller for web/HTML routes
# Provides current_user helper for non-authenticated sessions
class WebController < ActionController::Base
  helper_method :current_user

  private

  # TODO: Replace with actual authentication
  def current_user
    @current_user ||= User.find_by(email: 'default@example.com') ||
                      User.create!(email: 'default@example.com', name: 'Default User')
  end
end
