# frozen_string_literal: true

FactoryBot.define do
  factory :conversation_error do
    conversation
    source { 'actor' }
    error_type { 'api_error' }
    error_message { 'API request failed' }
    context { { attempt: 1 } }
    handled { false }

    trait :handled do
      handled { true }
      resolution { 'Retried successfully' }
    end
  end
end
