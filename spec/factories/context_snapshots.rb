# frozen_string_literal: true

FactoryBot.define do
  factory :context_snapshot do
    conversation
    compressed_context { 'Compressed conversation summary.' }
    key_points { ['Point 1', 'Point 2'] }
    token_count { 150 }
    status { :processing }

    trait :processing do
      status { :processing }
    end

    trait :completed do
      status { :completed }
      completed_at { Time.current }
    end

    trait :failed do
      status { :failed }
      completed_at { Time.current }
    end
  end
end
