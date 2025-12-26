# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ConversationFacade do
  let(:conversation) { create(:conversation) }
  let(:facade) { described_class.new(conversation) }

  describe '#initialize' do
    it 'stores the conversation' do
      expect(facade.conversation).to eq(conversation)
    end
  end

  describe '#add_adjunct' do
    it 'creates an adjunct for the conversation' do
      expect do
        facade.add_adjunct(:archivist, interval: 5)
      end.to change { conversation.adjuncts.count }.by(1)
    end
  end

  describe '#set_director_interval' do
    it 'updates the director interval setting' do
      facade.set_director_interval(10)

      expect(conversation.reload.director_interval).to eq(10)
    end
  end

  describe '#set_model' do
    it 'updates the actor model setting' do
      facade.set_model('anthropic/claude-3-opus')

      expect(conversation.reload.actor_model).to eq('anthropic/claude-3-opus')
    end
  end

  describe '#set_sampling' do
    it 'updates sampling parameters' do
      facade.set_sampling(temperature: 0.5, top_p: 0.9)

      expect(conversation.reload.sampling_params).to include('temperature' => 0.5, 'top_p' => 0.9)
    end
  end

  describe '#usage_summary' do
    before do
      create(:usage_log, conversation: conversation, operation: 'chat', total_tokens: 100, cost: 0.01)
      create(:usage_log, conversation: conversation, operation: 'chat', total_tokens: 150, cost: 0.015)
      create(:usage_log, conversation: conversation, operation: 'director', total_tokens: 50, cost: 0.005)
    end

    it 'returns aggregated usage data' do
      summary = facade.usage_summary

      expect(summary[:total_tokens]).to eq(300)
      expect(summary[:total_cost]).to eq(0.03)
      expect(summary[:call_count]).to eq(3)
    end

    it 'groups usage by operation' do
      summary = facade.usage_summary

      chat_usage = summary[:by_operation].find { |u| u[:operation] == 'chat' }
      expect(chat_usage[:tokens]).to eq(250)
      expect(chat_usage[:calls]).to eq(2)
    end
  end

  describe '#recent_usage' do
    before do
      create_list(:usage_log, 15, conversation: conversation)
    end

    it 'returns limited recent usage logs' do
      expect(facade.recent_usage(limit: 10).count).to eq(10)
    end

    it 'returns in descending order' do
      logs = facade.recent_usage(limit: 5)
      expect(logs.first.created_at).to be >= logs.last.created_at
    end
  end

  describe '#status' do
    before do
      create(:adjunct, :enabled, conversation: conversation)
      create(:adjunct, :disabled, conversation: conversation)
      # Create messages to set turn count
      create_list(:message, 5, conversation: conversation, role: 'user')
    end

    it 'returns conversation status' do
      status = facade.status

      expect(status[:turn_count]).to be_present
      expect(status[:active_adjuncts]).to eq(1)
    end

    it 'includes circuit breaker status when present' do
      create(:circuit_breaker, :tripped, conversation: conversation)

      status = facade.status
      expect(status[:circuit_breaker]).to eq('tripped')
    end
  end

  describe '#chat', :vcr do
    context 'when doing standard chat' do
      it 'delegates to ActorService' do
        actor_service = instance_double(ActorService)
        allow(ActorService).to receive(:new).with(conversation).and_return(actor_service)
        allow(actor_service).to receive(:chat).and_return({ response: 'Hello!' })

        result = facade.chat('Hi there')

        expect(actor_service).to have_received(:chat).with('Hi there', stream: false)
        expect(result[:response]).to eq('Hello!')
      end

      it 'tracks usage' do
        actor_service = instance_double(ActorService)
        allow(ActorService).to receive(:new).and_return(actor_service)
        allow(actor_service).to receive(:chat).and_return({
                                                            response: 'Hello!',
                                                            usage: { prompt_tokens: 10, completion_tokens: 20,
                                                                     total_tokens: 30 }
                                                          })

        expect do
          facade.chat('Hi')
        end.to change { conversation.usage_logs.count }.by(1)
      end
    end
  end

  describe '#trigger_director', :vcr do
    it 'delegates to DirectorService' do
      director_service = instance_double(DirectorService)
      allow(DirectorService).to receive(:new).with(conversation).and_return(director_service)
      allow(director_service).to receive(:process).and_return('Compressed context')

      facade.trigger_director

      expect(director_service).to have_received(:process)
    end
  end

  describe '#retry_last' do
    it 'delegates to MessageOperations' do
      message_ops = instance_double(MessageOperations)
      allow(MessageOperations).to receive(:new).with(conversation).and_return(message_ops)
      allow(message_ops).to receive(:retry_last).and_return({ response: 'Retried' })

      facade.retry_last

      expect(message_ops).to have_received(:retry_last).with(sampling_overrides: {})
    end
  end

  describe '#edit_message' do
    let(:message) { create(:message, conversation: conversation) }

    it 'delegates to MessageOperations for simple edit' do
      message_ops = instance_double(MessageOperations)
      allow(MessageOperations).to receive(:new).with(conversation).and_return(message_ops)
      allow(message_ops).to receive(:edit_message).and_return({ edited: true })

      facade.edit_message(message.id, 'New content')

      expect(message_ops).to have_received(:edit_message).with(message.id, 'New content')
    end

    it 'delegates to MessageOperations for edit and regenerate' do
      message_ops = instance_double(MessageOperations)
      allow(MessageOperations).to receive(:new).with(conversation).and_return(message_ops)
      allow(message_ops).to receive(:edit_and_regenerate).and_return({ regenerated: true })

      facade.edit_message(message.id, 'New content', regenerate: true)

      expect(message_ops).to have_received(:edit_and_regenerate).with(message.id, 'New content')
    end
  end
end
