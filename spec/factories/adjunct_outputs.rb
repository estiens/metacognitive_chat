# frozen_string_literal: true

FactoryBot.define do
  factory :adjunct_output do
    adjunct
    conversation
    output { { facts: ['Important fact'], entities: [] } }
    triggered_at_turn { 10 }
  end
end
