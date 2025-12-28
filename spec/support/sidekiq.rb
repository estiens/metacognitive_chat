# frozen_string_literal: true

require 'sidekiq/testing'

# Run Sidekiq jobs inline during tests so they execute synchronously
# This is essential for feature specs that depend on background job results
Sidekiq::Testing.inline!
