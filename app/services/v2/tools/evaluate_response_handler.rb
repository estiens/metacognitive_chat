# frozen_string_literal: true

module Tools
  class EvaluateResponseHandler < BaseHandler
    def execute
      message = conversation.messages.find(input[:message_id])
      criteria = input[:criteria] || %w[accuracy helpfulness clarity completeness]

      # Use LLM to evaluate
      evaluation = perform_evaluation(message, criteria)

      # Store evaluation as meta analysis
      conversation.meta_analyses.create!(
        analysis_type: :quality_evaluation,
        content: evaluation[:summary],
        suggestions: evaluation[:suggestions],
        metadata: {
          message_id: message.id,
          criteria: criteria,
          scores: evaluation[:scores],
          evaluated_by: agent.name
        }
      )

      succeed({
                success: true,
                message: "Evaluated message ##{message.id}",
                scores: evaluation[:scores],
                summary: evaluation[:summary],
                suggestions: evaluation[:suggestions]
              })
    rescue ActiveRecord::RecordNotFound
      raise("Message ##{input[:message_id]} not found")
    end

    private

    def perform_evaluation(message, criteria)
      prompt = <<~PROMPT
        Evaluate this response against the following criteria: #{criteria.join(', ')}

        Response to evaluate:
        #{message.content}

        For each criterion, provide a score from 1-10 and brief explanation.
        Then provide an overall summary and specific suggestions for improvement.

        Respond in JSON format:
        {
          "scores": { "criterion": { "score": N, "explanation": "..." } },
          "summary": "...",
          "suggestions": ["..."]
        }
      PROMPT

      client = OpenRouter::Client.new
      response = client.complete(
        [{ role: 'user', content: prompt }],
        model: 'openai/gpt-4o-mini',
        response_format: { type: 'json_object' }
      )

      JSON.parse(response.content).with_indifferent_access
    rescue JSON::ParserError
      { scores: {}, summary: 'Evaluation failed', suggestions: [] }
    end
  end
end
