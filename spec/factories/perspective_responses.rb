# frozen_string_literal: true

FactoryBot.define do
  factory :perspective_response do
    multi_perspective_query
    llm_config
    response_text { Faker::Lorem.paragraph }
    metadata { { model: 'anthropic/claude-3.5-sonnet', tokens: 150 } }
  end
end
