# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@example.com" }
    name { Faker::Name.name }
    password { 'password123' }
    password_confirmation { 'password123' }
    preferences { { 'default_model' => 'anthropic/claude-3.5-sonnet', 'enable_meta_loops' => true } }

    trait :admin do
      role { :admin }
    end
  end
end
