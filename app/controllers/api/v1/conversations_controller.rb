# frozen_string_literal: true

module Api
  module V1
    class ConversationsController < ApplicationController
      before_action :set_conversation, only: %i[show update destroy status]

      # GET /api/v1/conversations
      def index
        @conversations = Conversation.order(updated_at: :desc).limit(50)
        render json: @conversations
      end

      # GET /api/v1/conversations/:id
      def show
        render json: conversation_json(@conversation)
      end

      # POST /api/v1/conversations
      def create
        @conversation = Conversation.new(conversation_params)
        @conversation.user_id = params[:user_id] || 1 # Default user for now

        if @conversation.save
          render json: conversation_json(@conversation), status: :created
        else
          render json: { errors: @conversation.errors }, status: :unprocessable_content
        end
      end

      # PATCH /api/v1/conversations/:id
      def update
        if @conversation.update(conversation_params)
          render json: conversation_json(@conversation)
        else
          render json: { errors: @conversation.errors }, status: :unprocessable_content
        end
      end

      # DELETE /api/v1/conversations/:id
      def destroy
        @conversation.destroy
        head :no_content
      end

      # GET /api/v1/conversations/:id/status
      # Check if conversation is ready for next message
      def status
        render json: {
          id: @conversation.id,
          turn_count: @conversation.turn_count,
          waiting_for_director: @conversation.waiting_for_director?,
          director_interval: @conversation.director_interval,
          next_director_at: next_director_turn(@conversation)
        }
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:id])
      end

      def conversation_params
        params.require(:conversation).permit(:title, :system_prompt, settings: {})
      end

      def conversation_json(conv)
        {
          id: conv.id,
          title: conv.title,
          system_prompt: conv.system_prompt,
          settings: conv.settings,
          turn_count: conv.turn_count,
          waiting_for_director: conv.waiting_for_director?,
          created_at: conv.created_at,
          updated_at: conv.updated_at
        }
      end

      def next_director_turn(conv)
        return nil if conv.director_interval.zero?

        current = conv.turn_count
        interval = conv.director_interval
        ((current / interval) + 1) * interval
      end
    end
  end
end
