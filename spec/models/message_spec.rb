# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Message, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:role) }
    it { is_expected.to validate_presence_of(:content) }
    it { is_expected.to validate_inclusion_of(:role).in_array(%w[system user assistant tool]) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to have_many(:meta_analyses).dependent(:destroy) }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }

    before do
      create(:message, :user_message, conversation: conversation, created_at: 1.hour.ago)
      create(:message, :assistant_message, conversation: conversation, created_at: 30.minutes.ago)
      create(:message, :user_message, conversation: conversation, created_at: 10.minutes.ago)
    end

    it '.chronological orders by created_at' do
      expect(conversation.messages.chronological.first.created_at)
        .to be < conversation.messages.chronological.last.created_at
    end

    it '.user_messages returns only user messages' do
      expect(conversation.messages.user_messages.count).to eq(2)
    end

    it '.assistant_messages returns only assistant messages' do
      expect(conversation.messages.assistant_messages.count).to eq(1)
    end
  end

  describe '#estimate_tokens' do
    let(:message) { build(:message, content: 'a' * 400) }

    it 'estimates roughly 4 chars per token' do
      expect(message.estimate_tokens).to eq(100)
    end
  end

  describe '#compress!' do
    let(:message) { create(:message, token_count: 100) }

    it 'stores compressed content and metadata' do
      message.compress!('Short version')

      expect(message.compressed_content).to eq('Short version')
      expect(message.metadata['original_token_count']).to eq(100)
      expect(message.metadata['compressed_at']).to be_present
    end
  end

  describe '#highlight!' do
    let(:message) { create(:message, highlighted: false) }

    it 'marks the message as highlighted' do
      message.highlight!

      expect(message.reload.highlighted).to be(true)
    end
  end
end
