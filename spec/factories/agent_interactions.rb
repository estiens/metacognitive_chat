# frozen_string_literal: true

FactoryBot.define do
  factory :agent_interaction do
    conversation
    association :from_agent, factory: :agent
    association :to_agent, factory: :agent
    interaction_type { :note }
    content { 'This is a note from one agent to another.' }
    metadata { {} }
    applied { false }

    trait :note do
      interaction_type { :note }
    end

    trait :applied do
      applied { true }
      applied_at { Time.current }
    end
  end
end
