# frozen_string_literal: true

module Api
  module V1
    class AgentsController < ApplicationController
      before_action :set_conversation
      before_action :set_agent, only: %i[show update destroy reset_prompt]

      # GET /api/v1/conversations/:conversation_id/agents
      def index
        @agents = @conversation.agents.includes(:prompt_versions)
        render json: @agents, include: [:prompt_versions]
      end

      # GET /api/v1/conversations/:conversation_id/agents/:id
      def show
        render json: @agent, include: %i[prompt_versions tool_runs]
      end

      # POST /api/v1/conversations/:conversation_id/agents
      def create
        @agent = @conversation.agents.build(agent_params)

        if @agent.save
          render json: @agent, status: :created
        else
          render json: { errors: @agent.errors }, status: :unprocessable_content
        end
      end

      # PATCH /api/v1/conversations/:conversation_id/agents/:id
      def update
        if @agent.update(agent_params)
          render json: @agent
        else
          render json: { errors: @agent.errors }, status: :unprocessable_content
        end
      end

      # DELETE /api/v1/conversations/:conversation_id/agents/:id
      def destroy
        @agent.destroy
        head :no_content
      end

      # POST /api/v1/conversations/:conversation_id/agents/:id/reset_prompt
      def reset_prompt
        @agent.reset_prompt!
        render json: @agent
      end

      private

      def set_conversation
        @conversation = Conversation.find(params[:conversation_id])
      end

      def set_agent
        @agent = @conversation.agents.find(params[:id])
      end

      def agent_params
        params.require(:agent).permit(
          :name, :role, :model_id, :base_system_prompt,
          :active_system_prompt, :enabled, :priority,
          config: {}, available_tools: []
        )
      end
    end
  end
end
