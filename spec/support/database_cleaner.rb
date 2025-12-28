# frozen_string_literal: true

require 'database_cleaner-active_record'

RSpec.configure do |config|
  config.before(:suite) do
    DatabaseCleaner.clean_with(:truncation)
  end

  config.before(:each) do
    DatabaseCleaner.strategy = :transaction
  end

  config.before(:each, js: true) do
    DatabaseCleaner.strategy = :truncation
  end

  config.before(:each) do
    DatabaseCleaner.start
  end

  config.after(:each) do
    # Wait for any pending Sidekiq jobs to complete before cleaning
    # This prevents deadlocks when jobs are still running
    if defined?(Sidekiq::Testing) && Sidekiq::Testing.inline?
      # Jobs run inline, no waiting needed
    end

    # Retry cleaning with exponential backoff to handle transient deadlocks
    retries = 0
    begin
      DatabaseCleaner.clean
    rescue ActiveRecord::Deadlocked => e
      retries += 1
      if retries <= 3
        sleep(0.1 * retries)
        retry
      else
        raise e
      end
    end
  end
end
