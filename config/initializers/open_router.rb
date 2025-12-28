# frozen_string_literal: true

# Check for API key presence - support both naming conventions
api_key = ENV['OPENROUTER_API_KEY'] || ENV['OPEN_ROUTER_API_KEY']

if api_key.present?
  require 'open_router'

  OpenRouter.configure do |config|
    config.access_token = api_key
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
else
  # Log warning at boot time - don't crash, just warn
  Rails.logger.warn <<~WARNING
    [MetaCognitive Chat] OPENROUTER_API_KEY not configured!

    Chat functionality will not work without an API key.

    To fix this:
    1. Get an API key from https://openrouter.ai/keys
    2. Add to your environment: export OPENROUTER_API_KEY=your_key_here
    3. Or add to .env file: OPENROUTER_API_KEY=your_key_here
    4. Restart the Rails server
  WARNING
end
