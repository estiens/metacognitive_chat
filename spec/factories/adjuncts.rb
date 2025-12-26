# frozen_string_literal: true

FactoryBot.define do
  factory :adjunct do
    conversation
    name { 'Test Adjunct' }
    adjunct_type { 'archivist' }
    behavior_mode { 'observer' }
    prompt { 'Extract key information from this conversation.' }
    output_schema { { facts: { type: 'array' } } }
    trigger_interval { 10 }
    model_id { 'google/gemini-3-flash-preview' }
    enabled { true }

    trait :observer do
      behavior_mode { 'observer' }
    end

    trait :injector do
      behavior_mode { 'injector' }
      adjunct_type { 'memory_retriever' }
    end

    trait :archivist do
      adjunct_type { 'archivist' }
      behavior_mode { 'observer' }
    end

    trait :analyst do
      adjunct_type { 'analyst' }
      behavior_mode { 'observer' }
    end

    trait :tagger do
      adjunct_type { 'tagger' }
      behavior_mode { 'observer' }
    end

    trait :fact_checker do
      adjunct_type { 'fact_checker' }
      behavior_mode { 'injector' }
    end

    trait :disabled do
      enabled { false }
    end

    trait :enabled do
      enabled { true }
    end

    trait :custom do
      adjunct_type { 'custom' }
    end
  end
end
