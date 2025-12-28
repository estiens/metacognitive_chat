# frozen_string_literal: true

# Load model configuration from config/models.yml
module ModelsConfig
  class << self
    def config
      @config ||= YAML.load_file(Rails.root.join('config', 'models.yml')).with_indifferent_access
    end

    def actor_models
      config[:actor_models] || []
    end

    def director_models
      config[:director_models] || []
    end

    def defaults
      config[:defaults] || {}
    end

    def default_actor_model
      defaults[:actor_model] || 'anthropic/claude-3.5-sonnet'
    end

    def default_director_model
      defaults[:director_model] || 'anthropic/claude-3-haiku'
    end

    def default_temperature
      defaults[:temperature] || 0.7
    end

    def reload!
      @config = nil
      config
    end
  end
end
