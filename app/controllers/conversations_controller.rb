# frozen_string_literal: true

class ConversationsController < ApplicationController
  before_action :set_conversation, only: %i[show]

  def index
    # If there are conversations, redirect to the most recent one
    # Otherwise show the landing/empty page
    @conversations = current_user.conversations.order(updated_at: :desc)
  end

  def show
    @messages = @conversation.messages.order(:created_at)
    @current_conversation = @conversation # For sidebar highlighting
  end

  def new
    @conversation = Conversation.new
  end

  def create
    @conversation = current_user.conversations.new(base_conversation_params)
    @conversation.settings = build_settings
    @conversation.save!
    redirect_to @conversation
  rescue ActiveRecord::RecordInvalid => e
    # Re-populate form with the original params for error display
    @conversation = current_user.conversations.new(base_conversation_params)
    @conversation.settings = build_settings
    flash.now[:alert] = e.record.errors.full_messages.join(', ')
    render :new, status: :unprocessable_content
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:id])
  end

  def conversation_params
    params.fetch(:conversation, {}).permit(
      :title, :system_prompt, :conversation_type, :steering_prompt,
      :director_interval, :actor_model, :director_model, :parallel_models_preset,
      parallel_custom_models: [:id],
      parallel_model_prompts: {}
    )
  end

  def base_conversation_params
    params.fetch(:conversation, {}).permit(:title, :system_prompt, :conversation_type)
  end

  def build_settings
    settings = {}
    cp = conversation_params

    # Only store non-default values in settings
    settings['steering_prompt'] = cp[:steering_prompt] if cp[:steering_prompt].present?
    settings['director_interval'] = cp[:director_interval].to_i if cp[:director_interval].present?
    settings['actor_model'] = cp[:actor_model] if cp[:actor_model].present?
    settings['director_model'] = cp[:director_model] if cp[:director_model].present?
    settings['parallel_models_preset'] = cp[:parallel_models_preset] if cp[:parallel_models_preset].present?

    # Handle custom models for parallel chat
    if cp[:parallel_models_preset] == 'custom' && params.dig(:conversation, :parallel_custom_models).present?
      custom_models = params[:conversation][:parallel_custom_models].values
                                                                     .reject { |m| m[:id].blank? }
                                                                     .map do |m|
        model_config = ModelsConfig.actor_models.find { |am| am['id'] == m[:id] }
        { 'id' => m[:id], 'label' => model_config&.dig('name') || m[:id].split('/').last.titleize }
      end
      settings['parallel_custom_models'] = custom_models if custom_models.length >= 2
    end

    # Handle per-model prompt overrides
    if cp[:parallel_model_prompts].present?
      prompts = cp[:parallel_model_prompts].to_h.reject { |_, v| v.blank? }
      settings['parallel_model_prompts'] = prompts if prompts.present?
    end

    settings.presence || {}
  end
end
