# frozen_string_literal: true

# ConversationContext - Context building and management for conversations
#
# Handles:
#   - Building context for Actor (preamble + recent + new)
#   - Building context for Director (all since last compression)
#   - Turn counting and director triggers
#   - Context preamble management
#
module ConversationContext
  extend ActiveSupport::Concern

  # Count user turns (not total messages)
  def turn_count
    messages.where(role: 'user').count
  end

  # Should director run after this turn?
  def needs_director_pass?
    return false if director_interval.zero?

    turn_count.positive? && (turn_count % director_interval).zero?
  end

  # Is there a pending director pass we're waiting on?
  def waiting_for_director?
    context_snapshots.where(status: :processing).exists?
  end

  # Get the current context preamble (from last director pass)
  def current_context_preamble
    latest = context_snapshots.where(status: :completed).order(created_at: :desc).first
    latest&.content
  end

  # Get messages for actor (preamble + recent + new)
  def messages_for_actor(new_user_message = nil)
    msgs = []

    # Add context preamble if we have one
    if current_context_preamble.present?
      msgs << { role: 'user', content: current_context_preamble }
      msgs << { role: 'assistant', content: "I understand. I'll continue the conversation with this context in mind." }
    end

    # Add recent actual messages (excluding superseded ones)
    recent = messages
             .where("metadata->>'superseded' IS NULL OR metadata->>'superseded' != 'true'")
             .order(created_at: :desc)
             .limit(recent_messages_count)
             .reverse

    recent.each do |msg|
      msgs << { role: msg.role, content: msg.content }
    end

    # Add new user message if provided
    msgs << { role: 'user', content: new_user_message } if new_user_message.present?

    msgs
  end

  # Get full context for director (all messages since last compression)
  def messages_for_director
    last_snapshot = context_snapshots.where(status: :completed).order(created_at: :desc).first

    scope = if last_snapshot
              messages.where('created_at > ?', last_snapshot.created_at)
            else
              messages
            end

    # Exclude superseded messages
    scope.where("metadata->>'superseded' IS NULL OR metadata->>'superseded' != 'true'")
         .order(:created_at)
  end

  # Get raw messages as hash array (for LLM calls)
  def messages_as_context(scope = messages)
    scope.order(:created_at).map { |m| { role: m.role, content: m.content } }
  end

  # Estimate token count for context
  def estimated_context_tokens
    # Rough estimate: 4 chars per token
    messages_for_actor.sum { |m| m[:content].length / 4 }
  end

  # Check if context is getting large
  def context_needs_compression?(threshold: 8000)
    estimated_context_tokens > threshold
  end
end
