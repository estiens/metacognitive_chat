# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MetaLoop, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:loop_type) }
    it {
      is_expected.to validate_inclusion_of(:loop_type).in_array(%w[steering context_manager multi_perspective quality])
    }
    it { is_expected.to validate_numericality_of(:interval_messages).is_greater_than(0) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to have_many(:meta_analyses).dependent(:destroy) }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }
    let!(:steering_loop) { create(:meta_loop, :steering, conversation: conversation, enabled: true) }
    let!(:disabled_loop) { create(:meta_loop, :context_manager, :disabled, conversation: conversation) }

    it '.enabled returns only enabled loops' do
      expect(conversation.meta_loops.enabled.count).to eq(1)
    end

    it '.by_type filters by type' do
      expect(conversation.meta_loops.by_type('steering')).to include(steering_loop)
      expect(conversation.meta_loops.by_type('context_manager')).to include(disabled_loop)
    end
  end

  describe '#due?' do
    let(:conversation) { create(:conversation) }
    let(:meta_loop) { create(:meta_loop, conversation: conversation, interval_messages: 5) }

    it 'returns true when enough messages since last run' do
      create_list(:message, 5, conversation: conversation)
      expect(meta_loop.due?).to be(true)
    end

    it 'returns false when not enough messages' do
      create_list(:message, 3, conversation: conversation)
      expect(meta_loop.due?).to be(false)
    end

    it 'returns false when disabled' do
      meta_loop.update!(enabled: false)
      create_list(:message, 10, conversation: conversation)
      expect(meta_loop.due?).to be(false)
    end
  end

  describe '#mark_run!' do
    let(:meta_loop) { create(:meta_loop) }

    it 'updates last_run_at' do
      expect do
        meta_loop.mark_run!
      end.to(change { meta_loop.reload.last_run_at })
    end
  end
end
