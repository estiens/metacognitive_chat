# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Adjunct, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:adjunct_type) }
    it { is_expected.to validate_numericality_of(:trigger_interval).is_greater_than(0) }
    it { is_expected.to validate_inclusion_of(:behavior_mode).in_array(%w[observer injector]).allow_nil }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to have_many(:outputs).class_name('AdjunctOutput').dependent(:destroy) }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }

    let!(:observer_adjunct) { create(:adjunct, :observer, conversation: conversation, enabled: true) }
    let!(:injector_adjunct) { create(:adjunct, :injector, conversation: conversation, enabled: true) }
    let!(:disabled_adjunct) { create(:adjunct, :disabled, conversation: conversation) }

    it '.enabled returns only enabled adjuncts' do
      expect(conversation.adjuncts.enabled.count).to eq(2)
    end

    it '.observers returns only observers' do
      expect(conversation.adjuncts.observers).to include(observer_adjunct)
      expect(conversation.adjuncts.observers).not_to include(injector_adjunct)
    end

    it '.injectors returns only injectors' do
      expect(conversation.adjuncts.injectors).to include(injector_adjunct)
      expect(conversation.adjuncts.injectors).not_to include(observer_adjunct)
    end
  end

  describe '#observer? and #injector?' do
    context 'with explicit behavior_mode' do
      let(:observer) { build(:adjunct, behavior_mode: 'observer') }
      let(:injector) { build(:adjunct, behavior_mode: 'injector') }

      it 'correctly identifies observers' do
        expect(observer.observer?).to be(true)
        expect(observer.injector?).to be(false)
      end

      it 'correctly identifies injectors' do
        expect(injector.injector?).to be(true)
        expect(injector.observer?).to be(false)
      end
    end
  end

  describe '#should_trigger?' do
    let(:adjunct) { build(:adjunct, trigger_interval: 5, enabled: true) }

    it 'returns true when turn count is divisible by interval' do
      expect(adjunct.should_trigger?(10)).to be(true)
    end

    it 'returns false when turn count is not divisible' do
      expect(adjunct.should_trigger?(7)).to be(false)
    end

    it 'returns false when disabled' do
      adjunct.enabled = false
      expect(adjunct.should_trigger?(10)).to be(false)
    end
  end

  describe '.create_preset' do
    let(:conversation) { create(:conversation) }

    it 'creates an archivist adjunct with correct settings' do
      adjunct = Adjunct.create_preset(conversation: conversation, type: :archivist)

      expect(adjunct.name).to eq('Archivist')
      expect(adjunct.adjunct_type).to eq('archivist')
      expect(adjunct.behavior_mode).to eq('observer')
      expect(adjunct.enabled).to be(true)
    end

    it 'raises error for unknown type' do
      expect do
        Adjunct.create_preset(conversation: conversation, type: :unknown)
      end.to raise_error(ArgumentError)
    end
  end
end
