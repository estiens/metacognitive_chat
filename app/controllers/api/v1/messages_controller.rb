# frozen_string_literal: true

module Api
  module V1
    class MessagesController < ApplicationController
      before_action :set_conversation

      # GET /api/v1/conversations/:conversation_id/messages
      def index
        @messages = @conversation.messages.order(:created_at)
        render json: @messages
      end

      # POST /api/v1/conversations/:conversation_id/messages
      # Send a message and get response
      def create
        actor = ActorService.new(@conversation)
        result = actor.chat(params[:content])

        if result[:error] || result[:blocked] || result[:waiting]
          render json: {
            error: result[:error] || 'Request blocked',
            waiting: result[:waiting],
            blocked: result[:blocked],
            status: result[:status],
            retry_after: 2 # seconds
          }, status: :accepted
        else
          render json: {
            user_message: message_json(result[:user_message]),
            assistant_message: message_json(result[:assistant_message]),
            turn_count: result[:turn_count],
            director_triggered: result[:director_triggered]
          }, status: :created
        end
      end

      # GET /api/v1/conversations/:conversation_id/messages/:id
      def show
        @message = @conversation.messages.find(params[:id])
        render json: message_json(@message)
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:conversation_id])
      end

      def message_json(msg)
        {
          id: msg.id,
          role: msg.role,
          content: msg.content,
          created_at: msg.created_at
        }
      end
    end
  end
end
