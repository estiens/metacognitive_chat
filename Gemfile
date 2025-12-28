# frozen_string_literal: true

source 'https://rubygems.org'

ruby '4.0.0'

# Rails 8
gem 'rails', '~> 8.0'

# Database
gem 'pg'

# Web Server
gem 'puma', '>= 6.0'

# Hotwire
gem 'turbo-rails'
gem 'stimulus-rails'

# Assets & CSS
gem 'propshaft'
gem 'tailwindcss-rails'
gem 'jsbundling-rails'

# JSON
gem 'jbuilder'
gem 'oj'

# Redis & Background Jobs
gem 'redis'
gem 'sidekiq'

# CORS
gem 'rack-cors'

# Windows timezone data
gem 'tzinfo-data', platforms: %i[windows jruby]

# Boot speed
gem 'bootsnap', require: false

# Environment
gem 'dotenv-rails'

# Authentication
gem 'devise'

# LLM Integration
gem 'open_router_enhanced'

# Token Counting
gem 'tiktoken_ruby'

# Console
gem 'pry-rails'

group :development, :test do
  gem 'debug'

  # Testing
  gem 'factory_bot_rails'
  gem 'faker'
  gem 'rspec-rails'
  gem 'shoulda-matchers'

  # Code Quality
  gem 'rubocop', require: false
  gem 'rubocop-performance', require: false
  gem 'rubocop-rails', require: false
  gem 'rubocop-rspec', require: false
end

group :test do
  gem 'capybara'
  gem 'database_cleaner-active_record'
  gem 'selenium-webdriver'
  gem 'vcr'
  gem 'webmock'
end

group :development do
  gem 'annotate'
end
