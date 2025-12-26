# frozen_string_literal: true

class ConversationsController < WebController
  before_action :set_conversation, only: %i[show]

  def index
    @conversations = current_user.conversations.order(updated_at: :desc)
  end

  def show
    @messages = @conversation.messages.order(:created_at)
  end

  def new
    @conversation = Conversation.new
  end

  def create
    @conversation = current_user.conversations.create!(conversation_params)
    redirect_to @conversation
  rescue ActiveRecord::RecordInvalid => e
    @conversation = Conversation.new(conversation_params)
    flash.now[:alert] = e.message
    render :new, status: :unprocessable_entity
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:id])
  end

  def conversation_params
    params.fetch(:conversation, {}).permit(:title, :system_prompt, :director_interval, :actor_model, :director_model)
  end
end
