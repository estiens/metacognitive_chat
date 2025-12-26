# frozen_string_literal: true

# LlmClient - Centralized LLM interaction layer
#
# Wraps OpenRouter::Client with sensible defaults, reducing duplication
# across services. All LLM calls should go through this client.
#
# Usage:
#   client = LlmClient.new(model: 'anthropic/claude-3.5-sonnet')
#   response = client.complete(messages)
#   response = client.complete(messages, temperature: 0.3)
#
#   # With JSON schema
#   response = client.complete_json(messages, schema: { ... })
#
#   # Streaming
#   client.stream(messages) do |chunk|
#     puts chunk.content
#   end
#
class LlmClient
  # Default parameters for completions
  DEFAULTS = {
    max_tokens: 4000,
    temperature: 0.7
  }.freeze

  # Model presets for common use cases
  MODEL_PRESETS = {
    chat: 'anthropic/claude-3.5-sonnet',
    fast: 'anthropic/claude-3-haiku',
    director: 'anthropic/claude-3.5-sonnet',
    analysis: 'anthropic/claude-3.5-sonnet'
  }.freeze

  attr_reader :model, :defaults

  def initialize(model: nil, preset: nil, **defaults)
    @model = model || MODEL_PRESETS[preset&.to_sym] || MODEL_PRESETS[:chat]
    @defaults = DEFAULTS.merge(defaults)
    @client = OpenRouter::Client.new
  end

  # Standard completion
  #
  # @param messages [Array<Hash>] Array of {role:, content:} hashes
  # @param model [String] Override model for this call
  # @param params [Hash] Additional parameters (temperature, max_tokens, etc.)
  # @return [String] The response content
  def complete(messages, model: nil, **params)
    response = @client.complete(
      messages,
      model: model || @model,
      **@defaults.merge(params)
    )
    response.content
  end

  # Completion with JSON schema response format
  #
  # @param messages [Array<Hash>] Messages
  # @param schema [Hash] JSON schema properties
  # @param schema_name [String] Name for the schema
  # @param params [Hash] Additional parameters
  # @return [Hash] Parsed JSON response
  def complete_json(messages, schema:, schema_name: 'response', **params)
    response = @client.complete(
      messages,
      model: params[:model] || @model,
      **@defaults.merge(params).merge(
        response_format: {
          type: 'json_schema',
          json_schema: {
            name: schema_name,
            strict: true,
            schema: {
              type: 'object',
              properties: schema,
              required: schema.keys.map(&:to_s),
              additionalProperties: false
            }
          }
        }
      )
    )
    JSON.parse(response.content)
  rescue JSON::ParserError => e
    Rails.logger.warn("[LLMClient] Invalid JSON response: #{e.message}")
    { error: 'Invalid JSON response', raw: response&.content }
  end

  # Streaming completion
  #
  # @param messages [Array<Hash>] Messages
  # @param model [String] Override model
  # @param params [Hash] Additional parameters
  # @yield [chunk] Each chunk as it arrives
  # @return [String] Full accumulated content
  def stream(messages, model: nil, **params)
    full_content = ''

    @client.stream_complete(
      messages,
      model: model || @model,
      **@defaults.merge(params)
    ) do |chunk|
      if chunk.content
        full_content += chunk.content
        yield(chunk) if block_given?
      end
    end

    full_content
  end

  # Streaming with ActionCable broadcasting
  #
  # @param messages [Array<Hash>] Messages
  # @param conversation [Conversation] For broadcasting
  # @param message_id [Integer] Assistant message ID for updates
  # @param params [Hash] Additional parameters
  # @return [String] Full accumulated content
  def stream_to_cable(messages, conversation:, message_id:, **params)
    full_content = ''

    @client.stream_complete(
      messages,
      model: params[:model] || @model,
      **@defaults.merge(params)
    ) do |chunk|
      if chunk.content
        full_content += chunk.content
        ChatChannel.broadcast_chunk(
          conversation,
          chunk.content,
          message_id: message_id
        )
      end
    end

    ChatChannel.broadcast_complete(
      conversation,
      message_id: message_id,
      full_content: full_content
    )

    full_content
  end

  # Get raw response object (for when you need metadata)
  #
  # @param messages [Array<Hash>] Messages
  # @param params [Hash] Additional parameters
  # @return [OpenRouter::Response] Full response object
  def complete_raw(messages, **params)
    @client.complete(
      messages,
      model: params[:model] || @model,
      **@defaults.merge(params)
    )
  end

  # Class method for quick one-off completions
  def self.complete(messages, model: nil, **params)
    new(model: model).complete(messages, **params)
  end

  # Class method for quick streaming
  def self.stream(messages, model: nil, **params, &block)
    new(model: model).stream(messages, **params, &block)
  end
end
