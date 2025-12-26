# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UsageLog, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
  end

  describe 'factory' do
    it 'creates a valid usage log' do
      log = create(:usage_log)

      expect(log.operation).to eq('chat')
      expect(log.model_id).to eq('google/gemini-3-flash-preview')
      expect(log.total_tokens).to eq(150)
    end
  end
end
