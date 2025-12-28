# frozen_string_literal: true

# TODO: Refactor to strategy pattern for conversation types
# As we add more conversation types (director, parallel, synthesis, etc.),
# this controller should delegate to type-specific handler classes:
#   - DirectorChatHandler
#   - ParallelChatHandler
#   - etc.
# Each handler would encapsulate message creation, job queueing, and response rendering.

class MessagesController < ApplicationController
  before_action :set_conversation

  def create
    # Check for API key configuration
    return handle_configuration_error('API key not configured') unless api_key_configured?

    # Check guards (circuit breaker, waiting for director)
    guard_result = check_guards
    return handle_guard_failure(guard_result) if guard_result

    # Validate content presence
    content = params[:content].to_s.strip
    return handle_validation_error('Message cannot be empty') if content.blank?

    # Route to appropriate handler based on conversation type
    if @conversation.parallel_chat?
      handle_parallel_chat(content)
    else
      handle_director_chat(content)
    end
  end

  private

  def handle_director_chat(content)
    # Create messages with error handling
    begin
      @user_message = @conversation.messages.create!(
        role: 'user',
        content: content
      )

      @assistant_message = @conversation.messages.create!(
        role: 'assistant',
        content: ''
      )
    rescue ActiveRecord::RecordInvalid => e
      return handle_validation_error(e.record.errors.full_messages.first || 'Failed to create message')
    rescue StandardError => e
      Rails.logger.error("[MessagesController] Message creation failed: #{e.message}")
      return handle_validation_error('Something went wrong. Please try again.')
    end

    # Queue background job for LLM response
    ChatResponseJob.perform_async(@conversation.id, @user_message.id, @assistant_message.id)

    # Return immediately with user message and thinking indicator
    # Stimulus owns form state - we only append messages, never replace form
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.append('messages_list', partial: 'messages/message',
                                               locals: { message: @user_message }),
          turbo_stream.append('messages_list', partial: 'messages/thinking',
                                               locals: { message: @assistant_message }),
          turbo_stream.update("chat-errors-#{@conversation.id}", html: '')
        ]
      end
      format.html { redirect_to @conversation }
    end
  end

  def handle_parallel_chat(content)
    begin
      service = ParallelConversationService.new(@conversation)
      result = service.process_message(content)
      @user_message = result[:user_message]
      @assistant_messages = result[:assistant_messages]
    rescue ActiveRecord::RecordInvalid => e
      return handle_validation_error(e.record.errors.full_messages.first || 'Failed to create message')
    rescue StandardError => e
      Rails.logger.error("[MessagesController] Parallel message creation failed: #{e.message}")
      return handle_validation_error('Something went wrong. Please try again.')
    end

    # Return immediately with user message and parallel thinking indicators
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.append('messages_list', partial: 'messages/message',
                                               locals: { message: @user_message }),
          turbo_stream.append('messages_list', partial: 'messages/parallel_thinking',
                                               locals: { messages: @assistant_messages }),
          turbo_stream.update("chat-errors-#{@conversation.id}", html: '')
        ]
      end
      format.html { redirect_to @conversation }
    end
  end

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end

  def api_key_configured?
    ENV['OPENROUTER_API_KEY'].present? || ENV['OPEN_ROUTER_API_KEY'].present?
  end

  def check_guards
    # Check circuit breaker
    breaker = @conversation.circuit_breaker
    return { error: breaker.reason, type: :blocked } if breaker && !breaker.allows_continuation?

    # Check for director (using safe version that clears stuck)
    return { error: 'Director is analyzing the conversation', type: :pending_director } if @conversation.waiting_for_director_safe?

    nil
  end

  def handle_guard_failure(guard_result)
    # Stimulus owns form state - we only update errors, never replace form
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update("chat-errors-#{@conversation.id}",
                                                 partial: 'messages/error_message',
                                                 locals: { message: guard_result[:error], error_type: guard_result[:type] })
      end
      format.html { redirect_to @conversation, alert: guard_result[:error] }
    end
  end

  def handle_configuration_error(message)
    # Stimulus owns form state - we only update errors, never replace form
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update("chat-errors-#{@conversation.id}",
                                                 partial: 'messages/error_message',
                                                 locals: { message: message, error_type: 'configuration' })
      end
      format.html { redirect_to @conversation, alert: message }
    end
  end

  def handle_validation_error(message)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update("chat-errors-#{@conversation.id}",
                                                 partial: 'messages/error_message',
                                                 locals: { message: message, error_type: 'validation' })
      end
      format.html { redirect_to @conversation, alert: message }
    end
  end
end
