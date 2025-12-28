# frozen_string_literal: true

# Helpers for Turbo Native apps
# Detects native app requests and provides platform-specific helpers
module TurboNativeAuthentication
  extend ActiveSupport::Concern

  included do
    helper_method :turbo_native_app?, :turbo_ios_app?, :turbo_android_app?
  end

  private

  # Check if request is from a Turbo Native app
  def turbo_native_app?
    request.user_agent.to_s.include?('Turbo Native')
  end

  # Check if request is from iOS Turbo Native app
  def turbo_ios_app?
    turbo_native_app? && request.user_agent.to_s.include?('iOS')
  end

  # Check if request is from Android Turbo Native app
  def turbo_android_app?
    turbo_native_app? && request.user_agent.to_s.include?('Android')
  end

  # Send native bridge message (for haptics, alerts, etc.)
  def send_native_bridge_message(name, data = {})
    return unless turbo_native_app?

    {
      turbo_native: {
        action: name,
        data: data
      }
    }
  end
end
