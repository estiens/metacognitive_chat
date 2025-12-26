# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ChatChannel, type: :channel do
  let(:conversation) { create(:conversation) }

  describe '#subscribed' do
    it 'subscribes to the conversation stream' do
      subscribe(conversation_id: conversation.id)

      expect(subscription).to be_confirmed
      expect(subscription).to have_stream_for(conversation)
    end

    it 'rejects subscription for invalid conversation' do
      subscribe(conversation_id: 999_999)

      expect(subscription).to be_rejected
    end
  end

  describe '.broadcast_chunk' do
    it 'broadcasts a chunk message' do
      expect do
        described_class.broadcast_chunk(conversation, 'Hello', message_id: 123)
      end.to have_broadcasted_to(conversation).with(
        type: 'chunk',
        message_id: 123,
        content: 'Hello'
      )
    end
  end

  describe '.broadcast_complete' do
    it 'broadcasts a complete message' do
      expect do
        described_class.broadcast_complete(conversation, message_id: 123, full_content: 'Full text')
      end.to have_broadcasted_to(conversation).with(
        type: 'complete',
        message_id: 123,
        content: 'Full text'
      )
    end
  end

  describe '.broadcast_director_started' do
    it 'broadcasts director started event' do
      expect do
        described_class.broadcast_director_started(conversation)
      end.to have_broadcasted_to(conversation).with(type: 'director_started')
    end
  end

  describe '.broadcast_director_completed' do
    it 'broadcasts director completed event' do
      expect do
        described_class.broadcast_director_completed(conversation)
      end.to have_broadcasted_to(conversation).with(type: 'director_completed')
    end
  end
end
