# frozen_string_literal: true

module Api
  module V1
    class DirectorController < ApplicationController
      before_action :set_conversation

      # POST /api/v1/conversations/:conversation_id/director/analyze
      # Trigger director analysis
      def analyze
        orchestrator = DirectorOrchestrator.new(@conversation)
        result = orchestrator.analyze_and_act

        render json: result
      end

      # GET /api/v1/conversations/:conversation_id/director/status
      # Get director status and recent activity
      def status
        director = @conversation.director

        render json: {
          enabled: director&.enabled?,
          name: director&.name,
          model: director&.model_id,
          available_tools: director&.available_tools || [],
          recent_interventions: recent_interventions,
          pending_notes: director&.outgoing_interactions&.pending&.count || 0
        }
      end

      # POST /api/v1/conversations/:conversation_id/director/configure
      # Update director configuration
      def configure
        director = @conversation.director
        return render json: { error: 'No director configured' }, status: :not_found unless director

        if director.update(director_params)
          render json: director
        else
          render json: { errors: director.errors }, status: :unprocessable_content
        end
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:conversation_id])
      end

      def director_params
        params.require(:director).permit(
          :enabled, :model_id, :base_system_prompt,
          config: {}, available_tools: []
        )
      end

      def recent_interventions
        @conversation.tool_runs
                     .includes(:tool_definition)
                     .where(status: :completed)
                     .order(created_at: :desc)
                     .limit(5)
                     .map do |run|
                       {
                         tool: run.tool_definition.name,
                         at: run.completed_at,
                         output_preview: run.output.to_s.truncate(100)
                       }
        end
      end
    end
  end
end
