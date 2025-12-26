# frozen_string_literal: true

FactoryBot.define do
  factory :agent do
    conversation
    sequence(:name) { |n| "Agent #{n}" }
    role { :actor }
    model_id { 'google/gemini-3-flash-preview' }
    base_system_prompt { 'You are a helpful assistant.' }
    config { {} }
    enabled { true }
    priority { 0 }

    trait :director do
      role { :director }
      model_id { 'google/gemini-3-flash-preview' }
      base_system_prompt { 'You are a director managing conversation flow.' }
      config { { 'trigger_interval' => 5 } }
    end

    trait :critic do
      role { :critic }
    end

    trait :synthesizer do
      role { :synthesizer }
    end

    trait :custom do
      role { :custom }
    end

    trait :disabled do
      enabled { false }
    end

    trait :with_tools do
      available_tools { %w[adjust_system_prompt inject_context] }
    end
  end
end
