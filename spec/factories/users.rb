# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@example.com" }
    name { Faker::Name.name }
    preferences { { default_model: 'anthropic/claude-3.5-sonnet', enable_meta_loops: true } }
  end
end
