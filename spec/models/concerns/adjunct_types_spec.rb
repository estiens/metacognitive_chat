# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AdjunctTypes do
  describe '.all' do
    it 'loads types from YAML config' do
      expect(described_class.all).to be_a(Hash)
      expect(described_class.all).not_to be_empty
    end

    it 'includes expected observer types' do
      expect(described_class.all.keys).to include(:archivist, :analyst, :tagger, :summarizer, :extractor)
    end

    it 'includes expected injector types' do
      expect(described_class.all.keys).to include(:memory_retriever, :fact_checker)
    end
  end

  describe '.get' do
    it 'returns type definition by name' do
      result = described_class.get(:archivist)

      expect(result).to be_a(Hash)
      expect(result[:behavior]).to eq(:observer)
      expect(result[:prompt]).to be_present
      expect(result[:schema]).to be_a(Hash)
    end

    it 'accepts string type names' do
      result = described_class.get('analyst')
      expect(result).to be_present
    end

    it 'returns nil for unknown types' do
      expect(described_class.get(:nonexistent)).to be_nil
    end
  end

  describe '.valid?' do
    it 'returns true for valid types' do
      expect(described_class.valid?(:archivist)).to be true
      expect(described_class.valid?(:fact_checker)).to be true
    end

    it 'returns false for invalid types' do
      expect(described_class.valid?(:nonexistent)).to be false
    end
  end

  describe '.names' do
    it 'returns list of type names' do
      names = described_class.names

      expect(names).to be_an(Array)
      expect(names).to include(:archivist, :analyst)
    end
  end

  describe '.prompt_for' do
    it 'returns prompt for type' do
      prompt = described_class.prompt_for(:archivist)

      expect(prompt).to be_a(String)
      expect(prompt).to include('archivist')
    end

    it 'returns nil for unknown types' do
      expect(described_class.prompt_for(:nonexistent)).to be_nil
    end
  end

  describe '.schema_for' do
    it 'returns schema for type' do
      schema = described_class.schema_for(:archivist)

      expect(schema).to be_a(Hash)
      expect(schema.keys).to include(:facts, :entities)
    end

    it 'symbolizes schema keys deeply' do
      schema = described_class.schema_for(:archivist)

      expect(schema[:facts]).to be_a(Hash)
      expect(schema[:facts][:type]).to eq('array')
    end
  end

  describe '.behavior_for' do
    it 'returns :observer for observer types' do
      expect(described_class.behavior_for(:archivist)).to eq(:observer)
      expect(described_class.behavior_for(:analyst)).to eq(:observer)
    end

    it 'returns :injector for injector types' do
      expect(described_class.behavior_for(:memory_retriever)).to eq(:injector)
      expect(described_class.behavior_for(:fact_checker)).to eq(:injector)
    end
  end

  describe '.tools_for' do
    it 'returns tools array for type' do
      tools = described_class.tools_for(:archivist)

      expect(tools).to be_an(Array)
      expect(tools).to include(:store_to_vector_db)
    end

    it 'returns empty array for types without tools' do
      tools = described_class.tools_for(:tagger)
      expect(tools).to eq([])
    end

    it 'returns empty array for unknown types' do
      expect(described_class.tools_for(:nonexistent)).to eq([])
    end
  end

  describe '.observers' do
    it 'returns only observer types' do
      observers = described_class.observers

      observers.each_value do |config|
        expect(config[:behavior]).to eq(:observer)
      end
    end
  end

  describe '.injectors' do
    it 'returns only injector types' do
      injectors = described_class.injectors

      injectors.each_value do |config|
        expect(config[:behavior]).to eq(:injector)
      end
    end
  end

  describe '.reload!' do
    it 'reloads types from YAML' do
      # Cache the types first
      described_class.all

      # Reload should not raise
      expect { described_class.reload! }.not_to raise_error
    end
  end
end
