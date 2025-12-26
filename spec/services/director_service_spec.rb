# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DirectorService do
  let(:conversation) { create(:conversation) }
  let(:service) { described_class.new(conversation) }

  describe '#initialize' do
    it 'stores the conversation' do
      expect(service.conversation).to eq(conversation)
    end
  end

  describe '#run' do
    context 'when there are no messages' do
      it 'returns nil' do
        allow(conversation).to receive(:messages_for_director).and_return([])

        expect(service.run).to be_nil
      end
    end

    context 'when there are messages to compress' do
      let!(:messages) do
        [
          create(:message, conversation: conversation, role: 'user', content: 'What is Ruby?'),
          create(:message, conversation: conversation, role: 'assistant', content: 'Ruby is a programming language.')
        ]
      end

      before do
        allow(conversation).to receive(:messages_for_director).and_return(messages)
      end

      it 'returns a context preamble containing Conversation Context header' do
        response = double(content: 'You have been discussing Ruby programming.')

        # Create a client mock with flexible argument handling
        client_double = double('OpenRouter::Client')
        allow(OpenRouter::Client).to receive(:new).and_return(client_double)
        allow(client_double).to receive(:complete) { |*_args, **_kwargs| response }

        result = service.run

        expect(result).to include('Conversation Context')
        expect(result).to include('discussing Ruby')
      end
    end
  end
end
