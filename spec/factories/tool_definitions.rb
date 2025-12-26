# frozen_string_literal: true

FactoryBot.define do
  factory :tool_definition do
    sequence(:name) { |n| "tool_#{n}" }
    description { 'A test tool for testing purposes.' }
    parameters_schema do
      {
        type: 'object',
        properties: {
          input: { type: 'string', description: 'The input parameter' }
        },
        required: ['input']
      }
    end
    handler_class { 'Tools::TestHandler' }
    category { :custom }
    is_system { false }
    enabled { true }

    trait :system_tool do
      is_system { true }
      category { :orchestration }
    end

    trait :orchestration do
      category { :orchestration }
    end

    trait :analysis do
      category { :analysis }
    end

    trait :disabled do
      enabled { false }
    end
  end
end
