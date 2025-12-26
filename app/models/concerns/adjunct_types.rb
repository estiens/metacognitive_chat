# frozen_string_literal: true

# AdjunctTypes - Loads and manages adjunct type definitions from YAML
#
# Types are defined in config/adjunct_types.yml and cached on first access.
# Use AdjunctTypes.reload! to refresh the cache (e.g., in development).
#
# Usage:
#   AdjunctTypes.all                   # => { archivist: {...}, analyst: {...}, ... }
#   AdjunctTypes.get(:archivist)       # => { behavior: :observer, prompt: "...", ... }
#   AdjunctTypes.prompt_for(:archivist)
#   AdjunctTypes.schema_for(:archivist)
#   AdjunctTypes.behavior_for(:archivist)
#   AdjunctTypes.tools_for(:archivist)
#   AdjunctTypes.valid?(:archivist)    # => true
#
module AdjunctTypes
  CONFIG_PATH = Rails.root.join('config', 'adjunct_types.yml').freeze

  class << self
    # Get all adjunct type definitions
    def all
      @all ||= load_types
    end

    # Reload types from YAML (useful in development)
    def reload!
      @types = load_types
    end

    # Get a specific type definition
    def get(type_name)
      all[type_name.to_sym]
    end

    # Check if a type exists
    def valid?(type_name)
      all.key?(type_name.to_sym)
    end

    # Get list of type names
    def names
      all.keys
    end

    # Get prompt for a type
    def prompt_for(type_name)
      get(type_name)&.dig(:prompt)
    end

    # Get schema for a type
    def schema_for(type_name)
      get(type_name)&.dig(:schema)
    end

    # Get behavior mode for a type
    def behavior_for(type_name)
      get(type_name)&.dig(:behavior)
    end

    # Get tools for a type
    def tools_for(type_name)
      get(type_name)&.dig(:tools) || []
    end

    # Get all observer types
    def observers
      all.select { |_, config| config[:behavior] == :observer }
    end

    # Get all injector types
    def injectors
      all.select { |_, config| config[:behavior] == :injector }
    end

    private

    def load_types
      return {} unless File.exist?(CONFIG_PATH)

      raw = YAML.load_file(CONFIG_PATH, permitted_classes: [Symbol])
      normalize_types(raw)
    end

    def normalize_types(raw)
      raw.transform_keys(&:to_sym).transform_values do |config|
        {
          behavior: config['behavior']&.to_sym || :observer,
          tools: (config['tools'] || []).map(&:to_sym),
          prompt: config['prompt']&.strip,
          schema: deep_symbolize_keys(config['schema'] || {})
        }
      end
    end

    def deep_symbolize_keys(hash)
      return hash unless hash.is_a?(Hash)

      hash.transform_keys(&:to_sym).transform_values do |value|
        case value
        when Hash then deep_symbolize_keys(value)
        when Array then value.map { |v| v.is_a?(Hash) ? deep_symbolize_keys(v) : v }
        else value
        end
      end
    end
  end
end
