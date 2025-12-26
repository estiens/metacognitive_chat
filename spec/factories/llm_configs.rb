# frozen_string_literal: true

FactoryBot.define do
  factory :llm_config do
    sequence(:name) { |n| "Model #{n}" }
    model_id { 'google/gemini-3-flash-preview' }
    provider { 'google' }
    capabilities { { 'streaming' => true, 'tools' => true } }
    cost_per_token { 0.000003 }
    max_tokens { 4096 }
    default_params { { 'temperature' => 0.7 } }

    trait :openai do
      provider { 'openai' }
      model_id { 'gpt-4o' }
    end

    trait :google do
      provider { 'google' }
      model_id { 'gemini-pro' }
    end
  end
end
