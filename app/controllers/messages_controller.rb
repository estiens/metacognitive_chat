# frozen_string_literal: true

class MessagesController < WebController
  before_action :set_conversation

  def create
    actor = ActorService.new(@conversation)
    result = actor.chat(params[:content], stream: true)

    if result.failure?
      handle_failure(result)
    else
      handle_success(result)
    end
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end

  def handle_failure(result)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          'director-status',
          partial: 'messages/waiting_status'
        )
      end
      format.html { redirect_to @conversation, alert: result.error }
    end
  end

  def handle_success(result)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.append('messages_list', partial: 'messages/message',
                                               locals: { message: result.value[:user_message] }),
          turbo_stream.append('messages_list', partial: 'messages/message',
                                               locals: { message: result.value[:assistant_message] }),
          turbo_stream.replace('message_form', partial: 'messages/form',
                                               locals: { conversation: @conversation.reload })
        ]
      end
      format.html { redirect_to @conversation }
    end
  end
end
