# frozen_string_literal: true

module Tools
  class CompressContextHandler < BaseHandler
    def execute
      strategy = input[:strategy]
      input[:max_tokens] || 2000
      preserve_recent = input[:preserve_recent] || 5

      # Get messages to compress
      all_messages = conversation.messages.order(:created_at)
      recent_messages = all_messages.last(preserve_recent)
      older_messages = all_messages.where.not(id: recent_messages.map(&:id))

      return succeed({ success: true, message: 'No compression needed' }) if older_messages.empty?

      # Generate summary using LLM
      summary = generate_summary(older_messages, strategy)

      # Store the compressed context
      conversation.context_snapshots.create!(
        snapshot_type: :compression,
        content: summary,
        token_count: estimate_tokens(summary),
        metadata: {
          strategy: strategy,
          compressed_message_count: older_messages.count,
          preserved_message_count: preserve_recent,
          original_token_estimate: estimate_tokens(older_messages.map(&:content).join("\n"))
        }
      )

      succeed({
                success: true,
                message: "Compressed #{older_messages.count} messages using #{strategy} strategy",
                strategy: strategy,
                compressed_count: older_messages.count,
                summary_preview: summary.truncate(200)
              })
    end

    private

    def generate_summary(messages, strategy)
      prompt = case strategy
               when 'summarize'
                 'Summarize this conversation concisely, preserving key information and decisions:'
               when 'extract_key_points'
                 'Extract the key points, decisions, and important information from this conversation:'
               when 'progressive'
                 'Create a progressive summary that captures the evolution of the conversation:'
               when 'selective'
                 'Extract only the most important and actionable information from this conversation:'
               else
                 'Summarize this conversation:'
               end

      content = messages.map { |m| "#{m.role}: #{m.content}" }.join("\n\n")

      # Use LLM to generate summary
      client = OpenRouter::Client.new
      response = client.complete(
        [
          { role: 'system', content: 'You are a conversation summarizer. Be concise but thorough.' },
          { role: 'user', content: "#{prompt}\n\n#{content}" }
        ],
        model: 'openai/gpt-4o-mini',
        max_tokens: 500
      )

      response.content
    end

    def estimate_tokens(text)
      # Rough estimate: ~4 chars per token
      (text.length / 4.0).ceil
    end
  end
end
