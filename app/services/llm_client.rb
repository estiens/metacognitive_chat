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
#   # With reasoning mode (for supported models)
#   response = client.complete(messages, reasoning: { effort: 'high' })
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
    @client = OpenRouter::StreamingClient.new
  end

  # Build CompletionOptions from defaults + overrides
  # @param params [Hash] Override parameters
  # @return [OpenRouter::CompletionOptions]
  def build_options(**params)
    merged = @defaults.merge(params)
    OpenRouter::CompletionOptions.new(
      model: merged.delete(:model) || @model,
      **merged
    )
  end

  # Standard completion
  #
  # @param messages [Array<Hash>] Array of {role:, content:} hashes
  # @param params [Hash] Additional parameters (temperature, max_tokens, reasoning, etc.)
  # @return [String] The response content
  def complete(messages, **params)
    options = build_options(**params)
    response = @client.complete(messages, options)
    extract_content(response)
  end

  # Completion with JSON schema response format
  #
  # @param messages [Array<Hash>] Messages
  # @param schema [Hash] JSON schema properties
  # @param schema_name [String] Name for the schema
  # @param params [Hash] Additional parameters
  # @return [Hash] Parsed JSON response
  # @raise [LlmJsonParseError] When response cannot be parsed as JSON
  def complete_json(messages, schema:, schema_name: 'response', **params)
    options = build_options(
      response_format: build_json_schema_format(schema, schema_name),
      **params
    )
    response = @client.complete(messages, options)
    content = extract_content(response)
    JSON.parse(content)
  rescue JSON::ParserError => e
    Rails.logger.warn("[LLMClient] Invalid JSON response: #{e.message}")
    Rails.logger.debug("[LLMClient] Raw content: #{content&.truncate(500)}")
    raise LlmJsonParseError.new('Invalid JSON response from LLM', raw_content: content)
  end

  # Custom error for JSON parse failures
  class LlmJsonParseError < StandardError
    attr_reader :raw_content

    def initialize(message, raw_content: nil)
      @raw_content = raw_content
      super(message)
    end
  end

  # Streaming completion
  #
  # @param messages [Array<Hash>] Messages
  # @param params [Hash] Additional parameters
  # @yield [content] Each content chunk as it arrives
  # @return [String] Full accumulated content
  def stream(messages, **params)
    full_content = ''
    options = build_options(**params)

    @client.stream(messages, options) do |content|
      full_content += content
      yield(content) if block_given?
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
    options = build_options(**params)

    @client.stream(messages, options) do |content|
      full_content += content
      ChatChannel.broadcast_chunk(
        conversation,
        content,
        message_id: message_id
      )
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
    options = build_options(**params)
    @client.complete(messages, options)
  end

  # Completion with reasoning mode enabled
  # Returns both the content and reasoning (if available)
  #
  # @param messages [Array<Hash>] Messages
  # @param effort [String] Reasoning effort level: 'low', 'medium', 'high'
  # @param params [Hash] Additional parameters
  # @return [Hash] { content:, reasoning:, raw_response: }
  def complete_with_reasoning(messages, effort: 'medium', **params)
    options = build_options(reasoning: { effort: effort }, **params)
    response = @client.complete(messages, options)

    {
      content: extract_content(response),
      reasoning: extract_reasoning(response),
      raw_response: response
    }
  end

  # Class method for quick one-off completions
  def self.complete(messages, model: nil, **params)
    new(model: model).complete(messages, **params)
  end

  # Class method for quick streaming
  def self.stream(messages, model: nil, **params, &block)
    new(model: model).stream(messages, **params, &block)
  end

  private

  # Extract content from response, handling both standard and reasoning mode responses
  # Reasoning mode responses may have separate thinking/reasoning content
  #
  # @param response [OpenRouter::Response] The raw response object
  # @return [String] The extracted content
  def extract_content(response)
    # Standard response - just return content
    return response.content if response.content.present?

    # For reasoning mode responses (Responses API), check for output array
    if response.respond_to?(:output) && response.output.is_a?(Array)
      # Find the message output item (type: 'message')
      message_output = response.output.find { |item| item['type'] == 'message' }
      if message_output && message_output['content'].is_a?(Array)
        # Extract text from content array
        text_parts = message_output['content']
                       .select { |c| c['type'] == 'output_text' || c['type'] == 'text' }
                       .map { |c| c['text'] }
        return text_parts.join('') if text_parts.any?
      end
    end

    # Fallback - try to get any content we can
    response.content.to_s
  end

  # Extract reasoning/thinking content from reasoning mode responses
  #
  # @param response [OpenRouter::Response] The raw response object
  # @return [String, nil] The reasoning content if available
  def extract_reasoning(response)
    return nil unless response.respond_to?(:output) && response.output.is_a?(Array)

    # Find the reasoning output item (type: 'reasoning')
    reasoning_output = response.output.find { |item| item['type'] == 'reasoning' }
    return nil unless reasoning_output

    # Extract summary if available
    reasoning_output['summary'].presence
  end

  def build_json_schema_format(schema, schema_name)
    {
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
  end
end
