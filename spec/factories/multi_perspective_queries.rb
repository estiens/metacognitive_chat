# frozen_string_literal: true

FactoryBot.define do
  factory :multi_perspective_query do
    conversation
    original_message { association :message, conversation: conversation }
    query_text { Faker::Lorem.question }
    status { 'pending' }
    synthesis { nil }

    trait :pending do
      status { 'pending' }
    end

    trait :processing do
      status { 'processing' }
    end

    trait :completed do
      status { 'completed' }
      synthesis { Faker::Lorem.paragraph }
    end

    trait :failed do
      status { 'failed' }
      synthesis { 'Query failed' }
    end
  end
end
