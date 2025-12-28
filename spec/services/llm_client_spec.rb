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

  describe '#build_options' do
    let(:client) { described_class.new(model: 'test/model', temperature: 0.5) }

    it 'creates CompletionOptions with defaults' do
      options = client.build_options
      expect(options).to be_a(OpenRouter::CompletionOptions)
      expect(options.model).to eq('test/model')
      expect(options.temperature).to eq(0.5)
    end

    it 'allows parameter overrides' do
      options = client.build_options(temperature: 0.9, model: 'override/model')
      expect(options.model).to eq('override/model')
      expect(options.temperature).to eq(0.9)
    end
  end

  describe '#complete' do
    let(:client) { described_class.new }
    let(:openrouter_client) { instance_double(OpenRouter::StreamingClient) }
    let(:response) { double(content: 'Hello back!') }

    before do
      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete).and_return(response)
    end

    it 'returns response content' do
      result = client.complete(messages)
      expect(result).to eq('Hello back!')
    end

    it 'passes CompletionOptions with default model' do
      client.complete(messages)
      expect(openrouter_client).to have_received(:complete) do |msgs, options|
        expect(msgs).to eq(messages)
        expect(options).to be_a(OpenRouter::CompletionOptions)
        expect(options.model).to eq('anthropic/claude-3.5-sonnet')
      end
    end

    it 'allows model override' do
      client.complete(messages, model: 'openai/gpt-4o')
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options.model).to eq('openai/gpt-4o')
      end
    end

    it 'merges additional params into options' do
      client.complete(messages, temperature: 0.1)
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options.temperature).to eq(0.1)
      end
    end

    it 'supports reasoning parameter' do
      client.complete(messages, reasoning: { effort: 'high' })
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options.reasoning).to eq({ effort: 'high' })
      end
    end
  end

  describe '#complete_json' do
    let(:client) { described_class.new }
    let(:openrouter_client) { instance_double(OpenRouter::StreamingClient) }
    let(:response) { double(content: '{"name": "test", "value": 42}') }
    let(:schema) { { name: { type: 'string' }, value: { type: 'integer' } } }

    before do
      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete).and_return(response)
    end

    it 'parses JSON response' do
      result = client.complete_json(messages, schema: schema)
      expect(result).to eq({ 'name' => 'test', 'value' => 42 })
    end

    it 'includes JSON schema in CompletionOptions' do
      client.complete_json(messages, schema: schema, schema_name: 'test_schema')
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options).to be_a(OpenRouter::CompletionOptions)
        expect(options.response_format[:type]).to eq('json_schema')
        expect(options.response_format[:json_schema][:name]).to eq('test_schema')
      end
    end

    context 'with invalid JSON response' do
      let(:response) { double(content: 'not json') }

      it 'raises LlmJsonParseError' do
        expect {
          client.complete_json(messages, schema: schema)
        }.to raise_error(LlmClient::LlmJsonParseError) do |error|
          expect(error.message).to eq('Invalid JSON response from LLM')
          expect(error.raw_content).to eq('not json')
        end
      end
    end
  end

  describe '#stream' do
    let(:client) { described_class.new }
    let(:openrouter_client) { instance_double(OpenRouter::StreamingClient) }

    before do
      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
    end

    it 'accumulates content from chunks' do
      # Mock the gem's stream method to yield content chunks
      allow(openrouter_client).to receive(:stream) do |_messages, _options, &block|
        block.call('Hello')
        block.call(' ')
        block.call('world!')
      end

      result = client.stream(messages)
      expect(result).to eq('Hello world!')
    end

    it 'yields each chunk content' do
      yielded = []

      allow(openrouter_client).to receive(:stream) do |_messages, _options, &block|
        block.call('A')
        block.call('B')
      end

      client.stream(messages) { |content| yielded << content }
      expect(yielded).to eq(%w[A B])
    end

    it 'passes CompletionOptions with defaults' do
      allow(openrouter_client).to receive(:stream) do |msgs, options, &block|
        expect(msgs).to eq(messages)
        expect(options).to be_a(OpenRouter::CompletionOptions)
        expect(options.model).to eq('anthropic/claude-3.5-sonnet')
        expect(options.max_tokens).to eq(4000)
        expect(options.temperature).to eq(0.7)
        block.call('test')
      end

      client.stream(messages)
    end
  end

  describe '#complete_with_reasoning' do
    let(:client) { described_class.new }
    let(:openrouter_client) { instance_double(OpenRouter::StreamingClient) }
    let(:response) { double(content: 'The answer', output: nil) }

    before do
      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete).and_return(response)
    end

    it 'returns hash with content and reasoning' do
      result = client.complete_with_reasoning(messages)
      expect(result).to be_a(Hash)
      expect(result[:content]).to eq('The answer')
      expect(result[:reasoning]).to be_nil
      expect(result[:raw_response]).to eq(response)
    end

    it 'passes reasoning effort in options' do
      client.complete_with_reasoning(messages, effort: 'high')
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options.reasoning).to eq({ effort: 'high' })
      end
    end

    it 'defaults to medium effort' do
      client.complete_with_reasoning(messages)
      expect(openrouter_client).to have_received(:complete) do |_msgs, options|
        expect(options.reasoning).to eq({ effort: 'medium' })
      end
    end
  end

  describe '.complete' do
    it 'provides class-level convenience method' do
      openrouter_client = instance_double(OpenRouter::StreamingClient)
      response = double(content: 'Quick response')

      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
      allow(openrouter_client).to receive(:complete).and_return(response)

      result = described_class.complete(messages, model: 'anthropic/claude-3-haiku')
      expect(result).to eq('Quick response')
    end
  end

  describe 'reasoning mode response handling' do
    let(:client) { described_class.new }
    let(:openrouter_client) { instance_double(OpenRouter::StreamingClient) }

    before do
      allow(OpenRouter::StreamingClient).to receive(:new).and_return(openrouter_client)
    end

    it 'extracts content from reasoning mode response with output array' do
      reasoning_response = double(
        content: nil,
        output: [
          { 'type' => 'reasoning', 'summary' => 'I thought about this carefully' },
          {
            'type' => 'message',
            'content' => [
              { 'type' => 'output_text', 'text' => 'Here is my answer' }
            ]
          }
        ]
      )
      allow(openrouter_client).to receive(:complete).and_return(reasoning_response)

      result = client.complete(messages)
      expect(result).to eq('Here is my answer')
    end

    it 'falls back to content when output array is empty' do
      response = double(content: 'Regular response', output: [])
      allow(openrouter_client).to receive(:complete).and_return(response)

      result = client.complete(messages)
      expect(result).to eq('Regular response')
    end
  end
end
