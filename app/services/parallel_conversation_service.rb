# frozen_string_literal: true

# ParallelConversationService - Multi-model parallel responses
#
# User talks to 2+ models simultaneously, sees all responses.
# Different from meta-loop synthesis where user sees one merged response.
#
# Use cases:
#   - Qualitative (Claude) + Quantitative (GPT-4) perspectives
#   - Compare model responses side-by-side
#   - A/B test different models or prompts
#
class ParallelConversationService < PrimitiveService
  attr_reader :models

  def self.primitive_type
    :parallel_responder
  end

  # Preset model combinations
  PRESETS = {
    qualitative_quantitative: {
      models: [
        { id: 'anthropic/claude-3.5-sonnet', role: 'qualitative', label: 'Qualitative' },
        { id: 'openai/gpt-4o', role: 'quantitative', label: 'Quantitative' }
      ],
      description: 'Creative/empathetic vs analytical/precise'
    },
    creative_critical: {
      models: [
        { id: 'anthropic/claude-3.5-sonnet', role: 'creative', label: 'Creative',
          sampling: { temperature: 0.9 } },
        { id: 'anthropic/claude-3.5-sonnet', role: 'critical', label: 'Critical',
          sampling: { temperature: 0.3 } }
      ],
      description: 'Same model, different temperatures'
    },
    multi_provider: {
      models: [
        { id: 'anthropic/claude-3.5-sonnet', role: 'anthropic', label: 'Claude' },
        { id: 'openai/gpt-4o', role: 'openai', label: 'GPT-4' },
        { id: 'google/gemini-pro-1.5', role: 'google', label: 'Gemini' }
      ],
      description: 'Compare across providers'
    },
    fast_thorough: {
      models: [
        { id: 'anthropic/claude-3-haiku', role: 'fast', label: 'Quick Take' },
        { id: 'anthropic/claude-3-opus', role: 'thorough', label: 'Deep Analysis' }
      ],
      description: 'Speed vs depth tradeoff'
    }
  }.freeze

  def initialize(conversation, models: nil, preset: nil, config_overrides: {})
    super(conversation, config_overrides: config_overrides)

    @models = if preset
                PRESETS[preset.to_sym][:models]
              else
                models || default_models
              end
  end

  # Get responses from all models in parallel
  def perform(user_content)
    # Save user message once
    user_message = conversation.messages.create!(
      role: 'user',
      content: user_content
    )

    # Build context
    context = conversation.messages_for_actor

    # Query all models in parallel using threads
    responses = Parallel.map(@models, in_threads: @models.length) do |model_config|
      get_model_response(context, model_config)
    end

    # Store all responses
    stored_messages = responses.map.with_index do |response, idx|
      model_config = @models[idx]

      conversation.messages.create!(
        role: 'assistant',
        content: response[:content],
        metadata: {
          model_id: model_config[:id],
          model_role: model_config[:role],
          model_label: model_config[:label],
          parallel_response: true,
          response_index: idx
        }
      )
    end

    {
      user_message: user_message,
      responses: responses,
      messages: stored_messages,
      models: @models.map { |m| m[:label] }
    }
  end

  # Stream responses from all models (for real-time UI)
  def stream_parallel(user_content, &block)
    user_message = conversation.messages.create!(
      role: 'user',
      content: user_content
    )

    context = conversation.messages_for_actor

    # Create placeholder messages for each model
    placeholders = @models.map do |model_config|
      conversation.messages.create!(
        role: 'assistant',
        content: '',
        metadata: {
          model_id: model_config[:id],
          model_role: model_config[:role],
          model_label: model_config[:label],
          parallel_response: true
        }
      )
    end

    # Stream all in parallel
    threads = @models.each_with_index.map do |model_config, idx|
      Thread.new do
        stream_model_response(context, model_config, placeholders[idx], &block)
      end
    end

    threads.each(&:join)

    {
      user_message: user_message,
      messages: placeholders.map(&:reload)
    }
  end

  private

  def default_models
    PRESETS[:qualitative_quantitative][:models]
  end

  def get_model_response(context, model_config)
    client = OpenRouter::Client.new

    sampling = build_sampling_params(model_config)

    response = client.complete(
      context,
      model: model_config[:id],
      **sampling
    )

    {
      model_id: model_config[:id],
      role: model_config[:role],
      label: model_config[:label],
      content: response.content
    }
  rescue StandardError => e
    {
      model_id: model_config[:id],
      role: model_config[:role],
      label: model_config[:label],
      content: "[Error: #{e.message}]",
      error: true
    }
  end

  def stream_model_response(context, model_config, message)
    client = OpenRouter::Client.new
    sampling = build_sampling_params(model_config)
    full_content = ''

    client.stream_complete(
      context,
      model: model_config[:id],
      **sampling
    ) do |chunk|
      if chunk.content
        full_content += chunk.content

        # Broadcast chunk with model identifier
        if block_given?
          yield({
            model_id: model_config[:id],
            label: model_config[:label],
            message_id: message.id,
            chunk: chunk.content
          })
        end

        # Also broadcast via ActionCable
        ChatChannel.broadcast_to(conversation, {
                                   type: 'parallel_chunk',
                                   model_label: model_config[:label],
                                   message_id: message.id,
                                   chunk: chunk.content
                                 })
      end
    end

    message.update!(content: full_content)
    full_content
  rescue StandardError => e
    message.update!(content: "[Error: #{e.message}]")
    nil
  end

  def build_sampling_params(model_config)
    base = llm_params # From Primitive
    model_overrides = model_config[:sampling] || {}

    base.merge(model_overrides)
  end
end

# Add parallel gem for thread-based parallelism
# In Gemfile: gem 'parallel'
# For now, use simple Thread implementation
module Parallel
  def self.map(items, in_threads:, &block)
    threads = items.map do |item|
      Thread.new { block.call(item) }
    end
    threads.map(&:value)
  end
end
