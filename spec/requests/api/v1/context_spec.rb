# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Context', type: :request do
  let(:user) { create(:user) }
  let(:conversation) { create(:conversation, user: user) }

  describe 'GET /api/v1/conversations/:conversation_id/context' do
    before do
      create(:context_snapshot, :completed, conversation: conversation)
    end

    it 'returns context state' do
      get "/api/v1/conversations/#{conversation.id}/context"

      expect(response).to have_http_status(:ok)
      expect(json_response).to have_key('current_preamble')
      expect(json_response).to have_key('snapshots')
      expect(json_response).to have_key('waiting_for_director')
    end

    it 'returns recent snapshots' do
      get "/api/v1/conversations/#{conversation.id}/context"

      expect(json_response['snapshots']).to be_an(Array)
      expect(json_response['snapshots'].first).to have_key('status')
    end
  end

  describe 'POST /api/v1/conversations/:conversation_id/context/trigger_director' do
    context 'when director is not running' do
      before do
        allow_any_instance_of(Conversation).to receive(:waiting_for_director?).and_return(false)
        allow(DirectorJob).to receive(:perform_async)
      end

      it 'triggers the director' do
        post "/api/v1/conversations/#{conversation.id}/context/trigger_director"

        expect(response).to have_http_status(:ok)
        expect(json_response['status']).to eq('triggered')
        expect(DirectorJob).to have_received(:perform_async).with(conversation.id)
      end
    end

    context 'when director is already running' do
      before do
        allow_any_instance_of(Conversation).to receive(:waiting_for_director?).and_return(true)
      end

      it 'returns conflict status' do
        post "/api/v1/conversations/#{conversation.id}/context/trigger_director"

        expect(response).to have_http_status(:conflict)
        expect(json_response['error']).to eq('Director already running')
      end
    end
  end

  private

  def json_response
    JSON.parse(response.body)
  end
end
