# frozen_string_literal: true

# Service for handling parallel chat conversations where multiple models respond simultaneously
class ParallelConversationService
  # Model presets for parallel conversations
  PRESETS = {
    qualitative_quantitative: {
      name: 'Qualitative vs Quantitative',
      description: 'Compare creative vs analytical responses',
      models: [
        { id: 'anthropic/claude-sonnet-4.5', label: 'Claude (Creative)' },
        { id: 'deepseek/deepseek-v3.2', label: 'DeepSeek (Analytical)' }
      ]
    },
    multi_provider: {
      name: 'Multi-Provider',
      description: 'Compare responses from different AI providers',
      models: [
        { id: 'anthropic/claude-sonnet-4.5', label: 'Claude' },
        { id: 'openai/gpt-5.2', label: 'GPT-5' },
        { id: 'google/gemini-3-flash-preview', label: 'Gemini' }
      ]
    },
    fast_thorough: {
      name: 'Fast vs Thorough',
      description: 'Compare quick responses with detailed analysis',
      models: [
        { id: 'google/gemini-3-flash-preview', label: 'Fast (Gemini Flash)' },
        { id: 'anthropic/claude-sonnet-4.5', label: 'Thorough (Claude)' }
      ]
    }
  }.freeze

  attr_reader :conversation

  def initialize(conversation)
    @conversation = conversation
  end

  def models_for_preset(preset_key = nil)
    preset_key ||= conversation.parallel_models_preset

    # Handle custom model selection
    if preset_key.to_s == 'custom'
      custom_models = conversation.parallel_custom_models
      return custom_models.map(&:symbolize_keys) if custom_models.present?
      # Fallback to default if no custom models configured
      preset_key = 'qualitative_quantitative'
    end

    PRESETS.dig(preset_key.to_sym, :models) || PRESETS[:qualitative_quantitative][:models]
  end

  def system_prompt_for_model(model_id)
    conversation.system_prompt_for_model(model_id)
  end

  def process_message(content)
    # Create user message
    user_message = conversation.messages.create!(
      role: 'user',
      content: content
    )

    # Get models for this conversation's preset
    models = models_for_preset

    # Create placeholder assistant messages for each model
    assistant_messages = models.map do |model|
      conversation.messages.create!(
        role: 'assistant',
        content: '',
        metadata: {
          model_id: model[:id],
          model_label: model[:label],
          parallel: true,
          status: 'pending'
        }
      )
    end

    # Queue the parallel responses job
    ParallelChatJob.perform_async(
      conversation.id,
      user_message.id,
      assistant_messages.map(&:id)
    )

    {
      user_message: user_message,
      assistant_messages: assistant_messages
    }
  end

  def self.preset_options
    PRESETS.map { |key, value| [value[:name], key.to_s] }
  end
end
