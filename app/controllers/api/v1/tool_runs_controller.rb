# frozen_string_literal: true

module Api
  module V1
    class ToolRunsController < ApplicationController
      before_action :set_conversation
      before_action :set_tool_run, only: [:show]

      # GET /api/v1/conversations/:conversation_id/tool_runs
      def index
        @tool_runs = @conversation.tool_runs
                                  .includes(:agent, :tool_definition)
                                  .order(created_at: :desc)
                                  .limit(params[:limit] || 50)

        render json: @tool_runs, include: %i[agent tool_definition]
      end

      # GET /api/v1/conversations/:conversation_id/tool_runs/:id
      def show
        render json: @tool_run, include: %i[agent tool_definition agent_interaction]
      end

      # POST /api/v1/conversations/:conversation_id/tool_runs/execute
      # Manually execute a tool
      def execute
        orchestrator = DirectorOrchestrator.new(@conversation)
        result = orchestrator.force_tool(
          params[:tool_name],
          params[:arguments] || {}
        )

        render json: result
      rescue ActiveRecord::RecordNotFound => e
        render json: { error: e.message }, status: :not_found
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_content
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:conversation_id])
      end

      def set_tool_run
        @tool_run = @conversation.tool_runs.find(params[:id])
      end
    end
  end
end
