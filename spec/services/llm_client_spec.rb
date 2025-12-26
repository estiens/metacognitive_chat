# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LlmClient do
  let(:messages) { [{ role: 'user', content: 'Hello' }] }

  describe '#initialize' do
    it 'uses default model when none specified' do
      client = described_class.new
      expect(client.model).to eq('anthropic/claude-3.5-sonnet')
    end

    it 'accepts a custom model' do
      client = described_class.new(model: 'openai/gpt-4o')
      expect(client.model).to eq('openai/gpt-4o')
    end

    it 'resolves preset to model' do
      client = described_class.new(preset: :fast)
      expect(client.model).to eq('anthropic/claude-3-haiku')
    end

    it 'allows default overrides' do
      client = described_class.new(temperature: 0.3, max_tokens: 1000)
      expect(client.defaults[:temperature]).to eq(0.3)
      expect(client.defaults[:max_tokens]).to eq(1000)
    end
  end

  describe '#complete' do
    let(:client) { described_class.new }
    let(:openrouter_client) { double('OpenRouter::Client') }
    let(:response) { double(content: 'Hello back!') }

    before do
      allow(OpenRouter::Client).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete) { |*_args, **_kwargs| response }
    end

    it 'returns response content' do
      result = client.complete(messages)
      expect(result).to eq('Hello back!')
    end

    it 'uses default model' do
      client.complete(messages)
      expect(openrouter_client).to have_received(:complete) do |msgs, **params|
        expect(msgs).to eq(messages)
        expect(params[:model]).to eq('anthropic/claude-3.5-sonnet')
      end
    end

    it 'allows model override' do
      client.complete(messages, model: 'openai/gpt-4o')
      expect(openrouter_client).to have_received(:complete) do |_msgs, **params|
        expect(params[:model]).to eq('openai/gpt-4o')
      end
    end

    it 'merges additional params' do
      client.complete(messages, temperature: 0.1)
      expect(openrouter_client).to have_received(:complete) do |_msgs, **params|
        expect(params[:temperature]).to eq(0.1)
      end
    end
  end

  describe '#complete_json' do
    let(:client) { described_class.new }
    let(:openrouter_client) { double('OpenRouter::Client') }
    let(:response) { double(content: '{"name": "test", "value": 42}') }
    let(:schema) { { name: { type: 'string' }, value: { type: 'integer' } } }

    before do
      allow(OpenRouter::Client).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete) { |*_args, **_kwargs| response }
    end

    it 'parses JSON response' do
      result = client.complete_json(messages, schema: schema)
      expect(result).to eq({ 'name' => 'test', 'value' => 42 })
    end

    it 'includes JSON schema in request' do
      client.complete_json(messages, schema: schema, schema_name: 'test_schema')
      expect(openrouter_client).to have_received(:complete) do |_msgs, **params|
        expect(params[:response_format][:type]).to eq('json_schema')
        expect(params[:response_format][:json_schema][:name]).to eq('test_schema')
      end
    end

    context 'with invalid JSON response' do
      let(:response) { double(content: 'not json') }

      it 'returns error hash' do
        result = client.complete_json(messages, schema: schema)
        expect(result).to include(error: 'Invalid JSON response')
      end
    end
  end

  describe '#stream' do
    let(:client) { described_class.new }
    let(:openrouter_client) { double('OpenRouter::Client') }

    before do
      allow(OpenRouter::Client).to receive(:new).and_return(openrouter_client)
    end

    it 'accumulates content from chunks' do
      chunks = [
        double(content: 'Hello'),
        double(content: ' '),
        double(content: 'world!')
      ]

      allow(openrouter_client).to receive(:stream_complete) do |_messages, **_params, &block|
        chunks.each { |chunk| block.call(chunk) }
      end

      result = client.stream(messages)
      expect(result).to eq('Hello world!')
    end

    it 'yields each chunk' do
      chunks = [double(content: 'A'), double(content: 'B')]
      yielded = []

      allow(openrouter_client).to receive(:stream_complete) do |_messages, **_params, &block|
        chunks.each { |chunk| block.call(chunk) }
      end

      client.stream(messages) { |chunk| yielded << chunk }
      expect(yielded).to eq(chunks)
    end
  end

  describe '.complete' do
    it 'provides class-level convenience method' do
      openrouter_client = double('OpenRouter::Client')
      response = double(content: 'Quick response')

      allow(OpenRouter::Client).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete) { |*_args, **_kwargs| response }

      result = described_class.complete(messages, model: 'anthropic/claude-3-haiku')
      expect(result).to eq('Quick response')
    end
  end
end
