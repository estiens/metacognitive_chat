# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Conversations', type: :request do
  let(:user) { create(:user) }

  describe 'GET /api/v1/conversations' do
    before do
      create_list(:conversation, 3, user: user)
    end

    it 'returns a list of conversations' do
      get '/api/v1/conversations'

      expect(response).to have_http_status(:ok)
      expect(json_response.size).to eq(3)
    end

    it 'orders by updated_at desc' do
      get '/api/v1/conversations'

      expect(json_response.first['updated_at']).to be >= json_response.last['updated_at']
    end
  end

  describe 'GET /api/v1/conversations/:id' do
    let(:conversation) { create(:conversation, user: user, title: 'Test Chat') }

    it 'returns the conversation' do
      get "/api/v1/conversations/#{conversation.id}"

      expect(response).to have_http_status(:ok)
      expect(json_response['title']).to eq('Test Chat')
      expect(json_response['id']).to eq(conversation.id)
    end

    it 'returns 404 for non-existent conversation' do
      get '/api/v1/conversations/999999'

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/conversations' do
    let(:valid_params) do
      {
        conversation: {
          title: 'New Conversation'
        },
        user_id: user.id
      }
    end

    it 'creates a new conversation' do
      expect do
        post '/api/v1/conversations', params: valid_params
      end.to change { Conversation.count }.by(1)

      expect(response).to have_http_status(:created)
      expect(json_response['title']).to eq('New Conversation')
    end

    it 'returns errors for invalid params' do
      post '/api/v1/conversations', params: { conversation: { title: '' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response['errors']).to be_present
    end
  end

  describe 'PATCH /api/v1/conversations/:id' do
    let(:conversation) { create(:conversation, user: user, title: 'Original Title') }

    it 'updates the conversation' do
      patch "/api/v1/conversations/#{conversation.id}", params: {
        conversation: { title: 'Updated Title' }
      }

      expect(response).to have_http_status(:ok)
      expect(json_response['title']).to eq('Updated Title')
      expect(conversation.reload.title).to eq('Updated Title')
    end
  end

  describe 'DELETE /api/v1/conversations/:id' do
    let!(:conversation) { create(:conversation, user: user) }

    it 'deletes the conversation' do
      expect do
        delete "/api/v1/conversations/#{conversation.id}"
      end.to change { Conversation.count }.by(-1)

      expect(response).to have_http_status(:no_content)
    end
  end

  describe 'GET /api/v1/conversations/:id/status' do
    let(:conversation) { create(:conversation, user: user) }

    before do
      create_list(:message, 3, conversation: conversation, role: 'user')
    end

    it 'returns conversation status' do
      get "/api/v1/conversations/#{conversation.id}/status"

      expect(response).to have_http_status(:ok)
      expect(json_response['id']).to eq(conversation.id)
      expect(json_response).to have_key('turn_count')
      expect(json_response).to have_key('waiting_for_director')
      expect(json_response).to have_key('director_interval')
    end
  end

  private

  def json_response
    JSON.parse(response.body)
  end
end
