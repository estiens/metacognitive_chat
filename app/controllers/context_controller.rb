# frozen_string_literal: true

class ContextController < ApplicationController
  before_action :set_conversation

  def show
    @snapshots = @conversation.context_snapshots.order(created_at: :desc).limit(10)

    respond_to do |format|
      format.html do
        render partial: 'context/panel',
               locals: { conversation: @conversation, snapshots: @snapshots, triggered: false }
      end
    end
  end

  def trigger_director
    if @conversation.waiting_for_director?
      respond_to do |format|
        format.html do
          flash.now[:alert] = 'Director already running'
          render_panel(triggered: false)
        end
      end
    else
      # Create processing snapshot first so UI shows immediately
      snapshot = @conversation.context_snapshots.create!(
        status: :processing,
        compressed_context: '',
        key_points: { started_at: Time.current.iso8601 }
      )

      DirectorJob.perform_async(@conversation.id, snapshot.id)

      respond_to do |format|
        format.html { render_panel(triggered: true) }
      end
    end
  rescue StandardError => e
    Rails.logger.error("[ContextController] trigger_director failed: #{e.message}")
    respond_to do |format|
      format.html do
        flash.now[:alert] = 'Failed to start director'
        render_panel(triggered: false)
      end
    end
  end

  def update_settings
    errors = []

    # system_prompt is a column, not in settings JSONB
    errors.concat(@conversation.errors.full_messages) if params[:system_prompt].present? && !@conversation.update(system_prompt: params[:system_prompt])

    settings_params = params.fetch(:settings, {}).permit(
      :actor_model, :director_model, :steering_prompt,
      sampling: %i[temperature top_p max_tokens]
    )

    # Flatten sampling params into settings
    new_settings = settings_params.to_h.except('sampling')
    new_settings['sampling'] = (@conversation.sampling_params || {}).merge(settings_params[:sampling].to_h) if settings_params[:sampling].present?

    errors.concat(@conversation.errors.full_messages) unless @conversation.update(settings: (@conversation.settings || {}).merge(new_settings))

    respond_to do |format|
      if errors.any?
        format.html { render plain: errors.join(', '), status: :unprocessable_content }
      else
        format.html { render_panel(triggered: false) }
      end
    end
  rescue StandardError => e
    Rails.logger.error("[ContextController] update_settings failed: #{e.message}")
    respond_to do |format|
      format.html { render plain: 'Failed to save settings', status: :internal_server_error }
    end
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end

  def render_panel(triggered:)
    @snapshots = @conversation.context_snapshots.order(created_at: :desc).limit(10)
    render partial: 'context/panel',
           locals: { conversation: @conversation.reload, snapshots: @snapshots, triggered: triggered }
  end
end
