# frozen_string_literal: true

# Use different Redis databases for different environments to prevent job leakage
redis_db = Rails.env.test? ? 2 : 0
default_redis_url = "redis://localhost:6379/#{redis_db}"

Sidekiq.configure_server do |config|
  config.redis = { url: ENV.fetch('REDIS_URL', default_redis_url) }
end

Sidekiq.configure_client do |config|
  config.redis = { url: ENV.fetch('REDIS_URL', default_redis_url) }
end
