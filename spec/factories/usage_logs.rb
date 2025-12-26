# frozen_string_literal: true

FactoryBot.define do
  factory :usage_log do
    conversation
    operation { 'chat' }
    model_id { 'google/gemini-3-flash-preview' }
    prompt_tokens { 100 }
    completion_tokens { 50 }
    total_tokens { 150 }
    cost { 0.00045 }
    response_time_ms { 1500 }
    metadata { {} }
  end
end
