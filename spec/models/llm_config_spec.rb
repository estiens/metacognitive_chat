# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LlmConfig, type: :model do
  describe 'validations' do
    subject { build(:llm_config) }

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:model_id) }
    it { is_expected.to validate_presence_of(:provider) }
    it { is_expected.to validate_uniqueness_of(:name) }
  end

  describe 'associations' do
    it { is_expected.to have_many(:perspective_responses).dependent(:nullify) }
  end

  describe '#supports?' do
    let(:config) { build(:llm_config, capabilities: { 'streaming' => true, 'tools' => false }) }

    it 'returns true for supported capabilities' do
      expect(config.supports?(:streaming)).to be(true)
    end

    it 'returns false for unsupported capabilities' do
      expect(config.supports?(:tools)).to be(false)
    end

    it 'returns false for unknown capabilities' do
      expect(config.supports?(:vision)).to be_falsey
    end
  end

  describe 'scopes' do
    before do
      create(:llm_config, provider: 'google', name: 'Gemini Flash')
      create(:llm_config, :openai, name: 'GPT-4o')
    end

    it '.by_provider filters by provider' do
      expect(LlmConfig.by_provider('google').count).to eq(1)
    end
  end
end
