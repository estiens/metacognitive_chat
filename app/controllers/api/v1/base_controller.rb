# frozen_string_literal: true

module Api
  module V1
    class BaseController < ApplicationController
      before_action :set_current_user

      rescue_from ActiveRecord::RecordNotFound, with: :not_found
      rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_entity
      rescue_from ActionController::ParameterMissing, with: :bad_request

      private

      def set_current_user
        # Simple auth - in production, use proper authentication
        @current_user = User.find_by(id: request.headers['X-User-Id']) || User.first
      end

      def not_found(exception)
        render json: { error: 'Not found', message: exception.message }, status: :not_found
      end

      def unprocessable_entity(exception)
        render json: { error: 'Validation failed', messages: exception.record.errors.full_messages },
               status: :unprocessable_content
      end

      def bad_request(exception)
        render json: { error: 'Bad request', message: exception.message }, status: :bad_request
      end
    end
  end
end
