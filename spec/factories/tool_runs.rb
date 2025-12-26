# frozen_string_literal: true

FactoryBot.define do
  factory :tool_run do
    agent
    tool_definition
    conversation
    call_id { SecureRandom.uuid }
    input { { param: 'value' } }
    output { {} }
    status { 'pending' }

    trait :pending do
      status { 'pending' }
    end

    trait :running do
      status { 'running' }
      started_at { Time.current }
    end

    trait :completed do
      status { 'completed' }
      started_at { 2.seconds.ago }
      completed_at { Time.current }
      duration_ms { 2000 }
      output { { result: 'success' } }
    end

    trait :failed do
      status { 'failed' }
      started_at { 2.seconds.ago }
      completed_at { Time.current }
      error { 'Something went wrong' }
    end
  end
end
