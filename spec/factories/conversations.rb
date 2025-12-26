# frozen_string_literal: true

FactoryBot.define do
  factory :conversation do
    user
    title { Faker::Lorem.sentence(word_count: 3) }
    system_prompt { 'You are a helpful assistant.' }
    status { 'active' }
    settings { {} }

    trait :with_messages do
      after(:create) do |conversation|
        create(:message, :user_message, conversation: conversation)
        create(:message, :assistant_message, conversation: conversation)
      end
    end

    trait :with_director_settings do
      settings do
        {
          'director_interval' => 5,
          'director_model' => 'anthropic/claude-3-haiku',
          'actor_model' => 'anthropic/claude-3.5-sonnet'
        }
      end
    end
  end
end
