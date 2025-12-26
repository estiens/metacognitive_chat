# frozen_string_literal: true

FactoryBot.define do
  factory :tool_execution do
    conversation
    tool_definition
    request { 'Execute this tool' }
    parameters { { input: 'test' } }
    result { nil }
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
      result { { success: true } }
    end

    trait :failed do
      status { 'failed' }
      started_at { 2.seconds.ago }
      completed_at { Time.current }
      error_message { 'Execution failed' }
    end
  end
end
