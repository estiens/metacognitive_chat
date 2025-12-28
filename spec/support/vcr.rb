# frozen_string_literal: true

require 'vcr'

VCR.configure do |config|
  config.cassette_library_dir = 'spec/cassettes'
  config.hook_into :webmock
  config.configure_rspec_metadata!

  # Ignore localhost for Capybara, but record external API calls
  config.ignore_localhost = true

  config.default_cassette_options = {
    record: :new_episodes,
    match_requests_on: %i[method uri body],
    # Decode compressed response bodies before recording
    decode_compressed_response: true
  }

  # Filter sensitive data - handle both env var names that might be used
  config.filter_sensitive_data('<OPEN_ROUTER_API_KEY>') { ENV.fetch('OPEN_ROUTER_API_KEY', nil) }
  config.filter_sensitive_data('<OPENROUTER_API_KEY>') { ENV.fetch('OPENROUTER_API_KEY', nil) }

  # Filter Authorization header (Bearer token)
  config.filter_sensitive_data('<AUTHORIZATION>') do |interaction|
    interaction.request.headers['Authorization']&.first
  end

  # Filter any API key that appears in request body
  config.filter_sensitive_data('<FILTERED_API_KEY>') do |interaction|
    if interaction.request.body
      # Look for api_key patterns in JSON
      match = interaction.request.body.match(/"api_key"\s*:\s*"([^"]+)"/)
      match[1] if match
    end
  end

  # Allow external API calls to be recorded while Capybara uses localhost
  config.ignore_hosts(
    '127.0.0.1',
    'localhost',
    'chromedriver.storage.googleapis.com',
    'googlechromelabs.github.io'
  )

  # Allow OpenRouter API for recording
  config.allow_http_connections_when_no_cassette = false
end

# Configure WebMock to allow localhost for Capybara and external APIs for recording
WebMock.disable_net_connect!(
  allow_localhost: true,
  allow: [
    'chromedriver.storage.googleapis.com',
    'googlechromelabs.github.io',
    'openrouter.ai'  # Allow OpenRouter API for VCR recording
  ]
)
