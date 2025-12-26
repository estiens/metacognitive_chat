# frozen_string_literal: true

FactoryBot.define do
  factory :meta_analysis do
    message
    meta_loop
    analysis_type { 'quality' }
    result { { score: 0.85, feedback: 'Good response' } }
    suggested_action { 'No action needed' }
    applied { false }

    trait :applied do
      applied { true }
    end
  end
end
