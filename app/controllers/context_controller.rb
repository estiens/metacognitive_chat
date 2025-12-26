# frozen_string_literal: true

class ContextController < WebController
  before_action :set_conversation

  def show
    @snapshots = @conversation.context_snapshots.order(created_at: :desc).limit(10)

    respond_to do |format|
      format.html do
        render partial: 'context/panel',
               locals: { conversation: @conversation, snapshots: @snapshots, triggered: false }
      end
      format.turbo_stream
    end
  end

  private

  def set_conversation
    @conversation = Conversation.find(params[:conversation_id])
  end
end
