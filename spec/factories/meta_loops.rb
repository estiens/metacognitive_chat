# frozen_string_literal: true

FactoryBot.define do
  factory :meta_loop do
    conversation
    loop_type { 'steering' }
    interval_messages { 5 }
    config { { goals: [], constraints: [] } }
    enabled { true }

    trait :steering do
      loop_type { 'steering' }
    end

    trait :context_manager do
      loop_type { 'context_manager' }
      interval_messages { 10 }
    end

    trait :multi_perspective do
      loop_type { 'multi_perspective' }
      interval_messages { 0 }
    end

    trait :quality do
      loop_type { 'quality' }
      interval_messages { 3 }
    end

    trait :disabled do
      enabled { false }
    end
  end
end
