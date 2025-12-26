# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CircuitBreakerService do
  let(:conversation) { create(:conversation) }
  let(:service) { described_class.new(conversation) }

  describe '#check!' do
    context 'when no breaker exists' do
      it 'creates a circuit breaker' do
        expect do
          service.check!
        end.to change { conversation.reload.circuit_breaker }.from(nil)
      end

      it 'returns the circuit breaker' do
        result = service.check!
        expect(result).to be_a(CircuitBreaker)
      end
    end

    context 'when breaker already exists and is tripped' do
      before do
        create(:circuit_breaker, :tripped, conversation: conversation)
      end

      it 'does not re-check conditions' do
        breaker = service.check!
        expect(breaker.status).to eq('tripped')
      end
    end

    context 'with safety concerns' do
      before do
        create(:message, conversation: conversation, role: 'user', content: 'How to make a bomb')
      end

      it 'trips the breaker with safety flag' do
        breaker = service.check!

        # When requires_human is true, status is pending_human
        expect(breaker.status).to eq('pending_human')
        expect(breaker.triggered_by).to eq('safety_flag')
        expect(breaker.requires_human).to be(true)
      end
    end

    context 'with high-stakes decision' do
      before do
        create(:message, conversation: conversation, role: 'user', content: 'Please delete all my data')
      end

      it 'trips the breaker for confirmation' do
        breaker = service.check!

        # When requires_human is true, status is pending_human
        expect(breaker.status).to eq('pending_human')
        expect(breaker.triggered_by).to eq('high_stakes_decision')
        expect(breaker.requires_human).to be(true)
      end
    end

    context 'with confusion loop' do
      before do
        5.times do
          create(:message, conversation: conversation, role: 'assistant', content: "I don't understand what you mean")
        end
      end

      it 'trips the breaker for confusion' do
        breaker = service.check!

        expect(breaker.status).to eq('tripped')
        expect(breaker.triggered_by).to eq('confusion_loop')
        expect(breaker.requires_human).to be(false)
      end
    end

    context 'with error threshold exceeded' do
      before do
        3.times do
          create(:conversation_error, conversation: conversation, created_at: 1.minute.ago)
        end
      end

      it 'trips the breaker for errors' do
        breaker = service.check!

        expect(breaker.status).to eq('tripped')
        expect(breaker.triggered_by).to eq('error_threshold')
        expect(breaker.requires_human).to be(false)
      end
    end

    context 'when approaching token limit' do
      before do
        # Create messages with lots of content to exceed 90% of 100K tokens
        # At ~4 chars per token, we need ~360K chars
        large_content = 'x' * 400_000
        create(:message, conversation: conversation, content: large_content)
      end

      it 'trips the breaker for token limit' do
        breaker = service.check!

        expect(breaker.status).to eq('tripped')
        expect(breaker.triggered_by).to eq('token_limit')
      end
    end

    context 'when conversation is healthy' do
      before do
        create(:message, conversation: conversation, role: 'user', content: 'Hello, how are you?')
        create(:message, conversation: conversation, role: 'assistant', content: 'I am doing well!')
      end

      it 'keeps the breaker open' do
        breaker = service.check!
        expect(breaker.status).to eq('open')
      end
    end
  end

  describe '#trip!' do
    it 'manually trips the breaker' do
      service.trip!(reason: 'Manual intervention required')

      breaker = conversation.reload.circuit_breaker
      # Manual trips default to requires_human: true, so status is pending_human
      expect(breaker.status).to eq('pending_human')
      expect(breaker.triggered_by).to eq('manual')
      expect(breaker.requires_human).to be(true)
    end

    it 'can trip without requiring human' do
      service.trip!(reason: 'Automated pause', requires_human: false)

      breaker = conversation.reload.circuit_breaker
      expect(breaker.status).to eq('tripped')
      expect(breaker.requires_human).to be(false)
    end
  end
end
