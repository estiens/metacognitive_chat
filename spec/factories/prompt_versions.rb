# frozen_string_literal: true

FactoryBot.define do
  factory :prompt_version do
    agent
    prompt_text { 'This is the system prompt text.' }
    sequence(:version) { |n| n }
    change_reason { 'Initial version' }
    metadata { {} }

    trait :with_changed_by do
      association :changed_by_agent, factory: :agent
    end
  end
end
