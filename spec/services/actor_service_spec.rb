# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActorService do
  let(:conversation) { create(:conversation) }
  let(:service) { described_class.new(conversation) }

  describe '#initialize' do
    it 'stores the conversation' do
      expect(service.conversation).to eq(conversation)
    end
  end

  describe '#chat' do
    context 'when circuit breaker is tripped' do
      before do
        create(:circuit_breaker, :tripped, conversation: conversation)
      end

      it 'returns failure with blocked status' do
        result = service.chat('Hello')

        expect(result).to be_failure
        expect(result.metadata[:blocked]).to be(true)
        expect(result.metadata[:status]).to eq('tripped')
      end

      it 'does not create messages' do
        expect do
          service.chat('Hello')
        end.not_to(change { conversation.messages.count })
      end
    end

    context 'when waiting for director' do
      before do
        allow(conversation).to receive(:waiting_for_director?).and_return(true)
      end

      it 'returns failure with waiting status' do
        result = service.chat('Hello')

        expect(result).to be_failure
        expect(result.error).to eq('Waiting for director analysis')
        expect(result.metadata[:waiting]).to be(true)
      end
    end
  end

  describe '#stream_chat' do
    it 'delegates to chat with stream: true' do
      allow(service).to receive(:chat).and_return({ response: 'streamed' })

      service.stream_chat('Hello')

      expect(service).to have_received(:chat).with('Hello', stream: true)
    end
  end

  describe '#process_tool_request' do
    it 'delegates to ToolCoordinatorService' do
      coordinator = instance_double(ToolCoordinatorService)
      allow(ToolCoordinatorService).to receive(:new).with(conversation).and_return(coordinator)
      allow(coordinator).to receive(:process).and_return({ executed: true })

      result = service.process_tool_request({ tool: 'test' })

      expect(coordinator).to have_received(:process).with({ tool: 'test' })
      expect(result).to eq({ executed: true })
    end
  end
end
