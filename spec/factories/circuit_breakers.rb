# frozen_string_literal: true

FactoryBot.define do
  factory :circuit_breaker do
    conversation
    status { 'open' }
    reason { nil }
    triggered_by { nil }
    requires_human { false }
    metadata { {} }

    trait :requires_human do
      requires_human { true }
    end

    trait :approved do
      requires_human { true }
      human_approved_at { Time.current }
      human_approved_by { 'admin@example.com' }
    end
  end
end
