# frozen_string_literal: true

# GenerateTitleJob - Generates a title for conversations that don't have one
#
# Uses a fast/cheap model to analyze the first few messages and generate
# an appropriate title for the conversation.
#
class GenerateTitleJob
  include Sidekiq::Job

  sidekiq_options queue: :default, retry: 2

  # Use a fast, cheap model for title generation
  TITLE_MODEL = 'google/gemini-3-flash-preview'

  TITLE_PROMPT = <<~PROMPT
    Based on the conversation below, generate a short, descriptive title (3-6 words).
    The title should capture the main topic or purpose of the conversation.
    Return ONLY the title, nothing else. No quotes, no punctuation at the end.

    Conversation:
    %<messages>s
  PROMPT

  def perform(conversation_id)
    conversation = Conversation.find_by(id: conversation_id)
    return unless conversation
    return if conversation.title.present? # Already has a title

    title = generate_title(conversation)
    conversation.update!(title: title) if title.present?

    # Broadcast the title update via ActionCable
    broadcast_title_update(conversation, title)
  end

  private

  def generate_title(conversation)
    messages = conversation.messages.order(:created_at).limit(6)
    return default_title if messages.empty?

    formatted = messages.map { |m| "#{m.role.upcase}: #{m.content.truncate(200)}" }.join("\n")
    prompt = format(TITLE_PROMPT, messages: formatted)

    client = LlmClient.new(model: TITLE_MODEL)
    title = client.complete(
      [{ role: 'user', content: prompt }],
      max_tokens: 50,
      temperature: 0.3
    )

    title.strip.presence || default_title
  rescue StandardError => e
    Rails.logger.error("[GenerateTitleJob] Failed to generate title: #{e.message}")
    default_title
  end

  def default_title
    "Conversation #{Time.current.strftime('%b %d, %H:%M')}"
  end

  def broadcast_title_update(conversation, title)
    ChatChannel.broadcast_to(
      conversation,
      { type: 'title_updated', title: title }
    )
  rescue StandardError => e
    Rails.logger.warn("[GenerateTitleJob] Failed to broadcast title: #{e.message}")
  end
end
