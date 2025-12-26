# frozen_string_literal: true

class MessagesController < ApplicationController
  before_action :set_conversation

  def create
    actor = ActorService.new(@conversation)
    # Use streaming for real-time response via ActionCable
    result = actor.chat(params[:content], stream: true)

    if result[:error]
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            'director-status',
            partial: 'messages/waiting_status'
          )
        end
        format.html { redirect_to @conversation, alert: result[:error] }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.append('messages_list', partial: 'messages/message',
                                                 locals: { message: result[:user_message] }),
            turbo_stream.append('messages_list', partial: 'messages/message',
                                                 locals: { message: result[:assistant_message] }),
            turbo_stream.replace('message_form', partial: 'messages/form',
                                                 locals: { conversation: @conversation, director_triggered: result[:director_triggered] })
          ]
        end
        format.html { redirect_to @conversation }
      end
    end
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end
end
