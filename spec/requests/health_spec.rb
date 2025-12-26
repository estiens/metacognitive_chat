# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Health endpoint', type: :request do
  describe 'GET /health' do
    it 'returns OK' do
      get '/health'

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq('OK')
    end
  end
end
