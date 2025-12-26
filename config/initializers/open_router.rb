# frozen_string_literal: true

# Only configure if API key is present
if ENV['OPENROUTER_API_KEY'].present?
  require 'open_router'

  OpenRouter.configure do |config|
    config.access_token = ENV.fetch('OPENROUTER_API_KEY', nil)
    config.site_name = ENV.fetch('APP_NAME', 'MetaCognitive Chat')
    config.site_url = ENV.fetch('APP_URL', 'http://localhost:3000')

    # Response healing for non-native structured output models
    config.auto_heal_responses = true
    config.healer_model = 'openai/gpt-4o-mini'
    config.max_heal_attempts = 2

    # Strict mode for capability validation
    config.strict_mode = false

    # Request timeout
    config.request_timeout = 120
  end
end
