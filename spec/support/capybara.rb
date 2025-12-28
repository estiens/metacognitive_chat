# frozen_string_literal: true

require 'capybara/rspec'

Capybara.configure do |config|
  config.default_max_wait_time = 5
  config.default_normalize_ws = true
  config.save_path = Rails.root.join('tmp/capybara')
end

# Use Rack::Test for speed when JavaScript is not needed
Capybara.default_driver = :rack_test

# Use Selenium with headless Chrome for JavaScript tests
Capybara.javascript_driver = :selenium_headless

# Register headless Chrome driver
Capybara.register_driver :selenium_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless=new')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=1400,900')

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# Configure server for Selenium tests
Capybara.server = :puma, { Silent: true }

RSpec.configure do |config|
  config.include Capybara::DSL, type: :feature
  config.include Capybara::DSL, type: :system

  # Use transactional fixtures for non-JS tests, database_cleaner for JS tests
  config.before(:each, type: :feature) do |example|
    if example.metadata[:js]
      Capybara.current_driver = Capybara.javascript_driver
    end
  end

  config.after(:each, type: :feature) do
    Capybara.reset_sessions!
    Capybara.use_default_driver
  end
end
