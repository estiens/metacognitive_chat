# frozen_string_literal: true

module Api
  module V1
    class ContextController < ApplicationController
      before_action :set_conversation

      # GET /api/v1/conversations/:conversation_id/context
      # Get current context state
      def show
        render json: {
          current_preamble: @conversation.current_context_preamble,
          snapshots: @conversation.context_snapshots.recent.limit(5).map { |s| snapshot_json(s) },
          waiting_for_director: @conversation.waiting_for_director?
        }
      end

      # POST /api/v1/conversations/:conversation_id/context/trigger_director
      # Manually trigger a director pass
      def trigger_director
        if @conversation.waiting_for_director?
          render json: { error: 'Director already running' }, status: :conflict
        else
          DirectorJob.perform_async(@conversation.id)
          render json: { status: 'triggered' }
        end
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:conversation_id])
      end

      def snapshot_json(snapshot)
        {
          id: snapshot.id,
          status: snapshot.status,
          content_preview: snapshot.content&.truncate(200),
          key_points: snapshot.key_points,
          created_at: snapshot.created_at,
          completed_at: snapshot.completed_at
        }
      end
    end
  end
end
