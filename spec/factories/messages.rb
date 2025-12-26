# frozen_string_literal: true

FactoryBot.define do
  factory :message do
    conversation
    role { 'user' }
    content { Faker::Lorem.paragraph }
    metadata { {} }
    token_count { content.length / 4 }

    trait :user_message do
      role { 'user' }
    end

    trait :assistant_message do
      role { 'assistant' }
    end

    trait :system_message do
      role { 'system' }
    end

    trait :tool_message do
      role { 'tool' }
    end

    trait :highlighted do
      highlighted { true }
    end

    trait :compressed do
      compressed_content { Faker::Lorem.sentence }
    end
  end
end
