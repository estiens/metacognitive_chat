# frozen_string_literal: true

# AdjunctService - Runs an adjunct against conversation context
#
# Fire-and-forget by default: processes context, stores output, doesn't block chat.
# Can be made blocking via `.as_blocking` for injector-type adjuncts.
#
class AdjunctService < PrimitiveService
  attr_reader :adjunct

  def self.primitive_type
    :adjunct
  end

  def initialize(adjunct, config_overrides: {})
    @adjunct = adjunct
    super(adjunct.conversation, config_overrides: config_overrides)

    # Inherit blocking setting from adjunct model if set
    return unless adjunct.respond_to?(:blocking?) && adjunct.config.present?

    @config_overrides[:blocking] = adjunct.blocking?
  end

  # Override to use adjunct-specific type defaults
  def self.defaults
    # Will be overridden per-instance based on adjunct.primitive_type
    Primitive::DEFAULTS[:adjunct]
  end

  # Main operation
  def perform
    messages = build_messages
    return nil if messages.empty?

    output = get_structured_output(messages)

    store_output(output) if output.present?

    output
  end

  # Convenience: run synchronously
  def run
    perform
  end

  # For async execution
  def job_class
    AdjunctJob
  end

  private

  def build_messages
    context_messages = messages_since_last_run
    return [] if context_messages.empty?

    formatted_context = context_messages.map do |msg|
      "#{msg.role.upcase}: #{msg.content}"
    end.join("\n\n")

    [
      {
        role: 'user',
        content: <<~CONTENT
          #{adjunct.effective_prompt}

          ## Conversation Context

          #{formatted_context}
        CONTENT
      }
    ]
  end

  def messages_since_last_run
    last_turn = adjunct.last_run_turn

    if last_turn.positive?
      user_messages = conversation.messages.where(role: 'user').order(:created_at).to_a
      cutoff_index = [last_turn, user_messages.length].min
      cutoff_time = user_messages[cutoff_index - 1]&.created_at

      if cutoff_time
        conversation.messages.where('created_at > ?', cutoff_time).order(:created_at)
      else
        conversation.messages.order(:created_at)
      end
    else
      conversation.messages.order(:created_at)
    end
  end

  def get_structured_output(messages)
    client = OpenRouter::Client.new

    if adjunct.effective_schema.present?
      begin
        response = client.complete(
          messages,
          model: adjunct.model_id,
          max_tokens: 2000,
          temperature: 0.3,
          response_format: {
            type: 'json_schema',
            json_schema: {
              name: 'adjunct_output',
              strict: true,
              schema: {
                type: 'object',
                properties: adjunct.effective_schema,
                required: adjunct.effective_schema.keys,
                additionalProperties: false
              }
            }
          }
        )

        JSON.parse(response.content)
      rescue JSON::ParserError => e
        Rails.logger.warn("Adjunct #{adjunct.name} returned invalid JSON: #{e.message}")
        { error: 'Invalid JSON response', raw: response&.content }
      rescue StandardError => e
        Rails.logger.error("Adjunct #{adjunct.name} failed: #{e.message}")
        nil
      end
    else
      response = client.complete(
        messages,
        model: adjunct.model_id,
        max_tokens: 2000,
        temperature: 0.3
      )

      { text: response.content }
    end
  end

  def store_output(output)
    AdjunctOutput.create!(
      adjunct: adjunct,
      conversation: conversation,
      output: output,
      triggered_at_turn: conversation.turn_count
    )
  end
end
