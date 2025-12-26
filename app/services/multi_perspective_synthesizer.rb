# frozen_string_literal: true

# MultiPerspectiveSynthesizer - Behind-the-scenes multi-model synthesis
#
# Different from ParallelConversation: user sees ONE response.
# Meta-loop/Director calls multiple models, synthesizes, Actor presents result.
#
# Use cases:
#   - Pro/con analysis from different perspectives
#   - Fact-checking across models
#   - Consensus building
#   - Risk assessment (optimist vs pessimist)
#
class MultiPerspectiveSynthesizer < PrimitiveService
  def self.primitive_type
    :synthesizer
  end

  # Perspective presets
  PERSPECTIVES = {
    pro_con: {
      perspectives: [
        { role: 'advocate', prompt: 'Argue FOR this position. Be persuasive and highlight benefits.' },
        { role: 'critic', prompt: 'Argue AGAINST this position. Identify risks and downsides.' }
      ],
      synthesis_prompt: 'Synthesize these pro and con arguments into a balanced analysis.'
    },
    optimist_pessimist: {
      perspectives: [
        { role: 'optimist', prompt: 'Give the most optimistic realistic interpretation.' },
        { role: 'pessimist', prompt: 'Give the most pessimistic realistic interpretation.' }
      ],
      synthesis_prompt: 'Combine these perspectives into a realistic assessment.'
    },
    expert_panel: {
      perspectives: [
        { role: 'technical', prompt: 'Analyze from a technical/engineering perspective.' },
        { role: 'business', prompt: 'Analyze from a business/strategic perspective.' },
        { role: 'user', prompt: 'Analyze from an end-user/customer perspective.' }
      ],
      synthesis_prompt: 'Synthesize these expert perspectives into actionable recommendations.'
    },
    fact_check: {
      perspectives: [
        { role: 'verifier', prompt: 'Verify factual claims. Cite sources if possible.' },
        { role: 'skeptic', prompt: 'Challenge assumptions and identify potential misinformation.' }
      ],
      synthesis_prompt: 'Provide a fact-checked summary with confidence levels.'
    },
    creative_practical: {
      perspectives: [
        { role: 'creative', prompt: 'Explore creative, unconventional approaches.' },
        { role: 'practical', prompt: 'Focus on practical, immediately actionable solutions.' }
      ],
      synthesis_prompt: 'Blend creative ideas with practical implementation paths.'
    }
  }.freeze

  def initialize(conversation, preset: :pro_con, custom_perspectives: nil, config_overrides: {})
    super(conversation, config_overrides: config_overrides)

    if custom_perspectives
      @perspectives = custom_perspectives
      @synthesis_prompt = config_overrides[:synthesis_prompt] || 'Synthesize these perspectives.'
    else
      config = PERSPECTIVES[preset.to_sym]
      @perspectives = config[:perspectives]
      @synthesis_prompt = config[:synthesis_prompt]
    end
  end

  # Main entry: get synthesized response for a query
  def perform(query, context: nil)
    context ||= conversation.messages_for_actor

    # Step 1: Get all perspectives in parallel
    perspective_responses = gather_perspectives(query, context)

    # Step 2: Synthesize into single response
    synthesized = synthesize(query, perspective_responses)

    {
      query: query,
      perspectives: perspective_responses,
      synthesis: synthesized,
      perspective_count: @perspectives.length
    }
  end

  # For Director to use as a tool
  def as_tool_result(query)
    result = perform(query)

    # Format for injection into Actor context
    <<~RESULT
      ## Multi-Perspective Analysis

      #{result[:perspectives].map { |p| "### #{p[:role].titleize}\n#{p[:response]}" }.join("\n\n")}

      ## Synthesis
      #{result[:synthesis]}
    RESULT
  end

  private

  def gather_perspectives(query, context)
    # Use different models or same model with different prompts
    threads = @perspectives.map do |perspective|
      Thread.new do
        get_perspective(query, context, perspective)
      end
    end

    threads.map(&:value)
  end

  def get_perspective(query, context, perspective)
    client = OpenRouter::Client.new

    # Build perspective-specific prompt
    messages = context + [
      {
        role: 'system',
        content: perspective[:prompt]
      },
      {
        role: 'user',
        content: "Based on the conversation context, #{perspective[:prompt].downcase}\n\nQuery: #{query}"
      }
    ]

    # Use specified model or default
    model = perspective[:model] || 'anthropic/claude-3.5-sonnet'
    sampling = perspective[:sampling] || { temperature: 0.7 }

    response = client.complete(
      messages,
      model: model,
      **llm_params.merge(sampling)
    )

    {
      role: perspective[:role],
      prompt: perspective[:prompt],
      response: response.content,
      model: model
    }
  rescue StandardError => e
    {
      role: perspective[:role],
      response: "[Error getting perspective: #{e.message}]",
      error: true
    }
  end

  def synthesize(query, perspectives)
    client = OpenRouter::Client.new

    # Build synthesis prompt with all perspectives
    perspective_text = perspectives.map do |p|
      "## #{p[:role].to_s.titleize}\n#{p[:response]}"
    end.join("\n\n")

    messages = [
      {
        role: 'user',
        content: <<~PROMPT
          #{@synthesis_prompt}

          Original query: #{query}

          #{perspective_text}

          Provide a synthesized response that:
          1. Acknowledges the different viewpoints
          2. Identifies areas of agreement and disagreement
          3. Provides a balanced, actionable conclusion
        PROMPT
      }
    ]

    response = client.complete(
      messages,
      model: 'anthropic/claude-3.5-sonnet',
      **llm_params.merge(temperature: 0.5)
    )

    response.content
  rescue StandardError => e
    "[Error synthesizing perspectives: #{e.message}]"
  end
end

# Tool definition for Director to use
class MultiPerspectiveTool
  def self.definition
    {
      name: 'multi_perspective_analysis',
      description: 'Get multiple perspectives on a topic and synthesize them',
      parameters: {
        type: 'object',
        properties: {
          query: {
            type: 'string',
            description: 'The question or topic to analyze from multiple perspectives'
          },
          preset: {
            type: 'string',
            enum: MultiPerspectiveSynthesizer::PERSPECTIVES.keys.map(&:to_s),
            description: 'Which perspective preset to use'
          }
        },
        required: ['query']
      }
    }
  end

  def self.execute(conversation, params)
    preset = (params['preset'] || 'pro_con').to_sym
    query = params['query']

    synthesizer = MultiPerspectiveSynthesizer.new(conversation, preset: preset)
    synthesizer.as_tool_result(query)
  end
end
