# frozen_string_literal: true

module Tools
  class AnalyzeTrajectoryHandler < BaseHandler
    def execute
      lookback = input[:lookback_messages] || 10
      goals = input[:goals] || []

      messages = conversation.messages.order(created_at: :desc).limit(lookback).reverse

      analysis = perform_analysis(messages, goals)

      # Store analysis
      conversation.meta_analyses.create!(
        analysis_type: :trajectory_analysis,
        content: analysis[:summary],
        suggestions: analysis[:recommendations],
        metadata: {
          goals: goals,
          message_count: messages.count,
          drift_detected: analysis[:drift_detected],
          analyzed_by: agent.name
        }
      )

      succeed({
                success: true,
                message: 'Analyzed conversation trajectory',
                on_track: !analysis[:drift_detected],
                summary: analysis[:summary],
                recommendations: analysis[:recommendations]
              })
    end

    private

    def perform_analysis(messages, goals)
      prompt = <<~PROMPT
        Analyze this conversation's trajectory against these goals:
        #{goals.map { |g| "- #{g}" }.join("\n")}

        Recent conversation:
        #{messages.map { |m| "#{m.role}: #{m.content.truncate(500)}" }.join("\n\n")}

        Determine:
        1. Is the conversation on track toward the goals?
        2. Has there been any drift from the intended direction?
        3. What adjustments (if any) would help?
      PROMPT

      schema = {
        drift_detected: { type: 'boolean' },
        summary: { type: 'string' },
        recommendations: { type: 'array', items: { type: 'string' } }
      }

      LlmClient.new(preset: :fast).complete_json(
        [{ role: 'user', content: prompt }],
        schema: schema,
        schema_name: 'trajectory_analysis'
      ).with_indifferent_access
    rescue StandardError
      { drift_detected: false, summary: 'Analysis failed', recommendations: [] }
    end
  end
end
