# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Messages', type: :request do
  let(:user) { create(:user) }
  let(:conversation) { create(:conversation, user: user) }

  describe 'GET /api/v1/conversations/:conversation_id/messages' do
    before do
      create(:message, conversation: conversation, role: 'user', content: 'Hello')
      create(:message, conversation: conversation, role: 'assistant', content: 'Hi there!')
    end

    it 'returns a list of messages' do
      get "/api/v1/conversations/#{conversation.id}/messages"

      expect(response).to have_http_status(:ok)
      expect(json_response.size).to eq(2)
    end

    it 'orders messages chronologically' do
      get "/api/v1/conversations/#{conversation.id}/messages"

      expect(json_response.first['content']).to eq('Hello')
      expect(json_response.last['content']).to eq('Hi there!')
    end
  end

  describe 'GET /api/v1/conversations/:conversation_id/messages/:id' do
    let(:message) { create(:message, conversation: conversation, role: 'user', content: 'Test message') }

    it 'returns the message' do
      get "/api/v1/conversations/#{conversation.id}/messages/#{message.id}"

      expect(response).to have_http_status(:ok)
      expect(json_response['content']).to eq('Test message')
      expect(json_response['role']).to eq('user')
    end

    it 'returns 404 for non-existent message' do
      get "/api/v1/conversations/#{conversation.id}/messages/999999"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/conversations/:conversation_id/messages' do
    context 'when conversation is waiting for director' do
      before do
        allow_any_instance_of(Conversation).to receive(:waiting_for_director?).and_return(true)
      end

      it 'returns accepted status with waiting info' do
        post "/api/v1/conversations/#{conversation.id}/messages", params: { content: 'Hello' }

        expect(response).to have_http_status(:accepted)
        expect(json_response['error']).to eq('Waiting for director analysis')
        expect(json_response['waiting']).to be(true)
        expect(json_response['retry_after']).to eq(2)
      end
    end

    context 'when circuit breaker is tripped' do
      before do
        create(:circuit_breaker, :tripped, conversation: conversation)
      end

      it 'returns accepted status with blocked info' do
        post "/api/v1/conversations/#{conversation.id}/messages", params: { content: 'Hello' }

        expect(response).to have_http_status(:accepted)
        expect(json_response['blocked']).to be(true)
        expect(json_response['status']).to eq('tripped')
      end
    end

    context 'with successful chat' do
      let(:user_message) { create(:message, conversation: conversation, role: 'user', content: 'Hello') }
      let(:assistant_message) { create(:message, conversation: conversation, role: 'assistant', content: 'Hi there!') }

      before do
        # Stub the ActorService to return a successful ServiceResult
        actor_result = ServiceResult.success(
          user_message: user_message,
          assistant_message: assistant_message,
          response: 'Hi there!',
          turn_count: 2,
          director_triggered: false,
          adjuncts_triggered: []
        )
        allow_any_instance_of(ActorService).to receive(:chat).and_return(actor_result)
      end

      it 'returns created status with messages' do
        post "/api/v1/conversations/#{conversation.id}/messages", params: { content: 'Hello' }

        expect(response).to have_http_status(:created)
        expect(json_response['user_message']).to be_present
        expect(json_response['assistant_message']).to be_present
      end

      it 'returns turn count and director status' do
        post "/api/v1/conversations/#{conversation.id}/messages", params: { content: 'Hello' }

        expect(json_response['turn_count']).to eq(2)
        expect(json_response['director_triggered']).to be(false)
      end
    end
  end

  private

  def json_response
    JSON.parse(response.body)
  end
end
