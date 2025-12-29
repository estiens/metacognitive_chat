# frozen_string_literal: true

# DirectorService - Compresses context and provides steering
#
# The Director sees the full conversation and produces:
# 1. A compressed summary of the conversation history
# 2. Optional steering notes for the actor
#
# This becomes the "context preamble" that the Actor sees.
#
class DirectorService
  attr_reader :conversation

  DIRECTOR_PROMPT = <<~PROMPT
    You are a conversation director. Your job is to compress the conversation history and provide any necessary steering for the assistant.

    ## Your Output

    Produce a context summary that will be given to the assistant before it sees the most recent messages. This summary should:

    1. **Capture key information**: Important facts, decisions, user preferences, and context that the assistant needs to remember
    2. **Note the conversation trajectory**: What is the user trying to accomplish? What progress has been made?
    3. **Include steering if needed**: If the conversation is going off-track or the assistant needs guidance, include brief notes

    ## Format

    Write in second person ("You have been discussing...", "The user wants...").
    Be concise but complete. The assistant will only see this summary plus the last few messages, so don't omit important context.

    If steering is needed, add a section like:
    **Note:** [your guidance here]

    Do not include pleasantries or meta-commentary. Just the summary and any notes.
  PROMPT

  def initialize(conversation)
    @conversation = conversation
  end

  # Run the director pass and return the context preamble with metadata
  # @return [Hash] { content:, metadata: { tokens:, response_time_ms:, ... } }
  def run
    process_internal
  end

  # Alias for facade compatibility
  alias process run

  private

  def process_internal
    messages_to_compress = conversation.messages_for_director

    return { content: nil, metadata: {} } if messages_to_compress.empty?

    # Build the prompt for the director
    prompt = build_prompt(messages_to_compress)

    # Call the LLM and capture response metadata
    start_time = Time.current
    response = llm_client.complete_raw(
      [{ role: 'user', content: prompt }],
      max_tokens: 1500,
      temperature: 0.3
    )
    response_time_ms = ((Time.current - start_time) * 1000).round

    # Extract content and metadata
    content = build_context_preamble(response.content)
    metadata = {
      completion_tokens: response.usage&.dig(:completion_tokens),
      prompt_tokens: response.usage&.dig(:prompt_tokens),
      total_tokens: response.usage&.dig(:total_tokens),
      response_time_ms: response_time_ms,
      model_id: conversation.director_model
    }

    { content: content, metadata: metadata }
  end

  def llm_client
    @llm_client ||= LlmClient.new(model: conversation.director_model)
  end

  def build_prompt(messages)
    formatted_messages = messages.map do |msg|
      "#{msg.role.upcase}: #{msg.content}"
    end.join("\n\n")

    steering = conversation.steering_prompt
    steering_section = steering.present? ? "\n\n## Additional Steering Instructions\n#{steering}" : ''

    <<~PROMPT
      #{DIRECTOR_PROMPT}
      #{steering_section}

      ## Conversation to Summarize

      #{formatted_messages}

      ## Your Summary
    PROMPT
  end

  def build_context_preamble(director_output)
    # The director's output becomes the context preamble
    # We wrap it to make it clear this is context, not a message to respond to
    <<~PREAMBLE
      ## Conversation Context

      #{director_output}

      ---

      Continue the conversation naturally based on this context and the recent messages below.
    PREAMBLE
  end
end
