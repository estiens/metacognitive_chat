# frozen_string_literal: true

RSpec.configure do |config|
  # For request specs, use Warden test helpers
  config.include Warden::Test::Helpers, type: :request

  # For feature specs, use Warden test helpers (provides login_as method)
  config.include Warden::Test::Helpers, type: :feature

  # Clean up Warden after each test
  config.after(:each, type: :request) do
    Warden.test_reset!
  end

  config.after(:each, type: :feature) do
    Warden.test_reset!
  end
end
