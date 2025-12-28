# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Conversation, type: :model do
  describe 'validations' do
    # Title is now optional - auto-generated if blank
    it { is_expected.not_to validate_presence_of(:title) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to have_many(:messages).dependent(:destroy) }
    it { is_expected.to have_many(:context_snapshots).dependent(:destroy) }
    it { is_expected.to have_many(:adjuncts).dependent(:destroy) }
    it { is_expected.to have_many(:adjunct_outputs).dependent(:destroy) }
    it { is_expected.to have_many(:tool_executions).dependent(:destroy) }
    it { is_expected.to have_many(:conversation_errors).dependent(:destroy) }
    it { is_expected.to have_many(:usage_logs).dependent(:destroy) }
    it { is_expected.to have_one(:circuit_breaker).dependent(:destroy) }
  end

  describe 'settings accessors' do
    let(:conversation) { create(:conversation) }

    context 'with default settings' do
      it 'returns default director_interval' do
        expect(conversation.director_interval).to eq(5)
      end

      it 'returns default recent_messages_count' do
        expect(conversation.recent_messages_count).to eq(5)
      end

      it 'returns default director_model from config' do
        expect(conversation.director_model).to eq(ModelsConfig.default_director_model)
      end

      it 'returns default actor_model from config' do
        expect(conversation.actor_model).to eq(ModelsConfig.default_actor_model)
      end
    end

    context 'with custom settings' do
      before do
        conversation.update_settings!(
          'director_interval' => 10,
          'actor_model' => 'google/gemini-3-flash-preview'
        )
      end

      it 'returns custom director_interval' do
        expect(conversation.director_interval).to eq(10)
      end

      it 'returns custom actor_model' do
        expect(conversation.actor_model).to eq('google/gemini-3-flash-preview')
      end
    end
  end

  describe '#update_token_count!' do
    let(:conversation) { create(:conversation) }

    it 'sums message token counts' do
      create(:message, conversation: conversation, token_count: 100)
      create(:message, conversation: conversation, token_count: 50)

      conversation.update_token_count!

      expect(conversation.reload.token_count).to eq(150)
    end
  end

  describe '#turn_count' do
    let(:conversation) { create(:conversation) }

    it 'counts only user messages' do
      create(:message, :user_message, conversation: conversation)
      create(:message, :assistant_message, conversation: conversation)
      create(:message, :user_message, conversation: conversation)

      expect(conversation.turn_count).to eq(2)
    end
  end
end
