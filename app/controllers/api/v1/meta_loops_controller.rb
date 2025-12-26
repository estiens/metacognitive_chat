# frozen_string_literal: true

module Api
  module V1
    class MetaLoopsController < BaseController
      before_action :set_conversation
      before_action :set_meta_loop, only: %i[show update destroy trigger]

      # GET /api/v1/conversations/:conversation_id/meta_loops
      def index
        @meta_loops = @conversation.meta_loops
        render json: @meta_loops.map { |ml| meta_loop_json(ml) }
      end

      # GET /api/v1/conversations/:conversation_id/meta_loops/:id
      def show
        render json: meta_loop_json(@meta_loop, include_analyses: true)
      end

      # POST /api/v1/conversations/:conversation_id/meta_loops
      def create
        @meta_loop = @conversation.meta_loops.build(meta_loop_params)
        @meta_loop.save!
        render json: meta_loop_json(@meta_loop), status: :created
      end

      # PATCH /api/v1/conversations/:conversation_id/meta_loops/:id
      def update
        @meta_loop.update!(meta_loop_params)
        render json: meta_loop_json(@meta_loop)
      end

      # DELETE /api/v1/conversations/:conversation_id/meta_loops/:id
      def destroy
        @meta_loop.destroy!
        head :no_content
      end

      # POST /api/v1/conversations/:conversation_id/meta_loops/:id/trigger
      def trigger
        runner = MetaLoopRunner.new
        result = runner.run_loop(@conversation, @meta_loop)
        @meta_loop.mark_run!

        render json: {
          meta_loop: meta_loop_json(@meta_loop),
          result: result
        }
      end

      private

      def set_conversation
        @conversation = @current_user.conversations.find(params[:conversation_id])
      end

      def set_meta_loop
        @meta_loop = @conversation.meta_loops.find(params[:id])
      end

      def meta_loop_params
        params.require(:meta_loop).permit(
          :loop_type, :enabled, :interval_messages,
          config: {}
        )
      end

      def meta_loop_json(meta_loop, include_analyses: false)
        json = {
          id: meta_loop.id,
          loop_type: meta_loop.loop_type,
          enabled: meta_loop.enabled,
          interval_messages: meta_loop.interval_messages,
          config: meta_loop.config,
          last_run_at: meta_loop.last_run_at,
          due: meta_loop.due?,
          created_at: meta_loop.created_at
        }

        if include_analyses
          json[:recent_analyses] = meta_loop.meta_analyses.order(created_at: :desc).limit(10).map do |a|
            {
              id: a.id,
              analysis_type: a.analysis_type,
              result: a.result,
              applied: a.applied,
              created_at: a.created_at
            }
          end
        end

        json
      end
    end
  end
end
