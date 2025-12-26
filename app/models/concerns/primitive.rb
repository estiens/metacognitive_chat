# frozen_string_literal: true

# Primitive - Abstract base for all meta-cognitive primitives
#
# Provides shared behavior and configuration for:
#   - Actor, Director, Adjunct, ToolCoordinator, CircuitBreaker, ErrorHandler
#
# Key concepts:
#   - blocking?: Does this primitive gate the conversation flow?
#   - priority: Job queue priority (critical, high, default, low)
#   - timeout: Max execution time before fallback
#   - sampling: LLM sampling parameters (temperature, min_p, etc.)
#
# Each primitive type has sane defaults that can be overridden per-instance.
#
module Primitive
  extend ActiveSupport::Concern

  # Default sampling parameters
  SAMPLING_DEFAULTS = {
    temperature: 0.7,
    min_p: 0.0,
    top_p: 1.0,
    top_k: 0, # 0 = disabled
    frequency_penalty: 0.0,
    presence_penalty: 0.0,
    max_tokens: 4000
  }.freeze

  # Default configurations per primitive type
  # Override these at the instance level via `config` jsonb column
  DEFAULTS = {
    actor: {
      blocking: true,
      priority: :critical,
      timeout: 60,
      retryable: true,
      max_retries: 2,
      sampling: {
        temperature: 0.7,
        min_p: 0.0,
        top_p: 1.0,
        max_tokens: 4000
      }
    },
    director: {
      blocking: true,
      priority: :high,
      timeout: 30,
      retryable: true,
      max_retries: 1,
      sampling: {
        temperature: 0.3,   # More deterministic for meta-analysis
        min_p: 0.1,
        top_p: 0.9,
        max_tokens: 2000
      }
    },
    adjunct: {
      blocking: false,
      priority: :low,
      timeout: 45,
      retryable: false,
      max_retries: 0,
      sampling: {
        temperature: 0.3,
        min_p: 0.1,
        max_tokens: 2000
      }
    },
    tool_coordinator: {
      blocking: true,
      priority: :high,
      timeout: 30,
      retryable: true,
      max_retries: 2,
      sampling: {
        temperature: 0.1,   # Very deterministic for tool parsing
        min_p: 0.2,
        max_tokens: 1000
      }
    },
    circuit_breaker: {
      blocking: true,
      priority: :critical,
      timeout: 5,
      retryable: false,
      max_retries: 0,
      sampling: {} # Doesn't use LLM
    },
    error_handler: {
      blocking: false,
      priority: :default,
      timeout: 10,
      retryable: false,
      max_retries: 0,
      sampling: {}
    },
    # Adjunct subtypes
    archivist: {
      blocking: false,
      priority: :low,
      timeout: 45,
      retryable: false,
      max_retries: 0,
      sampling: {
        temperature: 0.2, # Very structured output
        min_p: 0.1,
        max_tokens: 2000
      }
    },
    analyst: {
      blocking: false,
      priority: :low,
      timeout: 30,
      retryable: false,
      max_retries: 0,
      sampling: {
        temperature: 0.4,
        min_p: 0.1,
        max_tokens: 1500
      }
    },
    injector: {
      blocking: true,
      priority: :default,
      timeout: 20,
      retryable: true,
      max_retries: 1,
      sampling: {
        temperature: 0.3,
        min_p: 0.1,
        max_tokens: 1000
      }
    },
    # Multi-perspective / parallel
    parallel_responder: {
      blocking: true,
      priority: :high,
      timeout: 45,
      retryable: false,
      max_retries: 0,
      sampling: {
        temperature: 0.7,
        max_tokens: 4000
      }
    },
    synthesizer: {
      blocking: true,
      priority: :high,
      timeout: 30,
      retryable: true,
      max_retries: 1,
      sampling: {
        temperature: 0.5,
        min_p: 0.1,
        max_tokens: 3000
      }
    }
  }.freeze

  included do
    # Expect models to have a `config` jsonb column and a `primitive_type` method
  end

  # Get the primitive type (override in subclass or use column)
  def primitive_type
    raise NotImplementedError, 'Subclass must define primitive_type'
  end

  # --- Execution Config ---

  def blocking?
    config_value(:blocking)
  end

  def non_blocking?
    !blocking?
  end

  def priority
    config_value(:priority)
  end

  def queue_name
    case priority
    when :critical then :critical
    when :high then :default
    when :default then :default
    when :low then :low
    else :default
    end
  end

  def timeout
    config_value(:timeout)
  end

  def retryable?
    config_value(:retryable)
  end

  def max_retries
    config_value(:max_retries)
  end

  # --- Sampling Parameters ---

  def sampling_params
    defaults = DEFAULTS.dig(primitive_type.to_sym, :sampling) || SAMPLING_DEFAULTS
    overrides = config&.dig('sampling') || {}

    defaults.merge(overrides.symbolize_keys)
  end

  def temperature
    sampling_params[:temperature]
  end

  def min_p
    sampling_params[:min_p]
  end

  def top_p
    sampling_params[:top_p]
  end

  def top_k
    sampling_params[:top_k]
  end

  def frequency_penalty
    sampling_params[:frequency_penalty]
  end

  def presence_penalty
    sampling_params[:presence_penalty]
  end

  def max_tokens
    sampling_params[:max_tokens]
  end

  # Build params hash for OpenRouter client
  def llm_params
    params = {
      max_tokens: max_tokens,
      temperature: temperature
    }

    # Only include non-default values
    params[:min_p] = min_p if min_p&.positive?
    params[:top_p] = top_p if top_p && top_p < 1.0
    params[:top_k] = top_k if top_k&.positive?
    params[:frequency_penalty] = frequency_penalty if frequency_penalty && frequency_penalty != 0
    params[:presence_penalty] = presence_penalty if presence_penalty && presence_penalty != 0

    params
  end

  # --- Config Setters ---

  def set_config!(key, value)
    new_config = (config || {}).merge(key.to_s => value)
    update!(config: new_config)
  end

  def set_sampling!(params)
    current_sampling = config&.dig('sampling') || {}
    new_sampling = current_sampling.merge(params.stringify_keys)
    set_config!('sampling', new_sampling)
  end

  def make_blocking!
    set_config!(:blocking, true)
  end

  def make_non_blocking!
    set_config!(:blocking, false)
  end

  # Convenience setters for common sampling params
  def set_temperature!(value)
    set_sampling!(temperature: value)
  end

  def set_min_p!(value)
    set_sampling!(min_p: value)
  end

  def set_max_tokens!(value)
    set_sampling!(max_tokens: value)
  end

  private

  def config_value(key)
    return config[key.to_s] if config.present? && config.key?(key.to_s)

    defaults = DEFAULTS[primitive_type.to_sym] || {}
    defaults[key]
  end
end
