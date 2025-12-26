# frozen_string_literal: true

module Api
  module V1
    class MultiPerspectiveController < BaseController
      before_action :set_conversation

      # POST /api/v1/conversations/:conversation_id/multi_perspective
      def create
        query_text = params[:query] || @conversation.messages.user_messages.last&.content

        return render json: { error: 'No query provided' }, status: :bad_request unless query_text.present?

        # Run synchronously or async based on parameter
        if params[:async]
          MultiPerspectiveJob.perform_later(@conversation.id, query_text)
          render json: { status: 'queued', message: 'Multi-perspective query queued' }, status: :accepted
        else
          meta_loop = @conversation.meta_loops.find_or_create_by!(loop_type: 'multi_perspective') do |ml|
            ml.interval_messages = 0
            ml.enabled = true
            ml.config = MetaLoop::LOOP_TYPES[:multi_perspective][:default_config]
          end

          runner = MetaLoopRunner.new
          result = runner.run_multi_perspective(@conversation, meta_loop, query: query_text)

          render json: result, status: :created
        end
      end

      # GET /api/v1/conversations/:conversation_id/multi_perspective/:id
      def show
        @query = @conversation.multi_perspective_queries.find(params[:id])
        render json: query_json(@query)
      end

      # GET /api/v1/conversations/:conversation_id/multi_perspective
      def index
        @queries = @conversation.multi_perspective_queries.order(created_at: :desc)
        render json: @queries.map { |q| query_json(q, brief: true) }
      end

      private

      def set_conversation
        @conversation = @current_user.conversations.find(params[:conversation_id])
      end

      def query_json(query, brief: false)
        json = {
          id: query.id,
          query_text: query.query_text,
          status: query.status,
          synthesis: query.synthesis,
          created_at: query.created_at
        }

        unless brief
          json[:responses] = query.perspective_responses.map do |r|
            {
              id: r.id,
              model: r.model_name,
              response_text: r.response_text,
              metadata: r.metadata
            }
          end
        end

        json
      end
    end
  end
end
