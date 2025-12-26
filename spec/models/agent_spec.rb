# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Agent, type: :model do
  describe 'validations' do
    subject { build(:agent) }

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:model_id) }
    it { is_expected.to validate_uniqueness_of(:name).scoped_to(:conversation_id) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to have_many(:tool_runs).dependent(:destroy) }
    it { is_expected.to have_many(:prompt_versions).dependent(:destroy) }
  end

  describe 'enums' do
    it {
      is_expected.to define_enum_for(:role).with_values(director: 0, actor: 1, critic: 2, synthesizer: 3, custom: 4)
    }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }

    before do
      create(:agent, conversation: conversation, enabled: true)
      create(:agent, :disabled, conversation: conversation)
    end

    it '.enabled returns only enabled agents' do
      expect(Agent.enabled.count).to eq(1)
    end
  end

  describe '#should_trigger?' do
    let(:agent) { build(:agent, :director, enabled: true) }

    before { agent.config['trigger_interval'] = 5 }

    it 'returns true for directors at correct interval' do
      expect(agent.should_trigger?(10)).to be(true)
    end

    it 'returns false for non-directors' do
      agent.role = :actor
      expect(agent.should_trigger?(10)).to be(false)
    end

    it 'returns false when not at interval' do
      expect(agent.should_trigger?(7)).to be(false)
    end
  end

  describe '#update_prompt!' do
    let(:agent) { create(:agent) }

    it 'creates a prompt version and updates active prompt' do
      expect do
        agent.update_prompt!('New prompt', reason: 'Testing')
      end.to change { agent.prompt_versions.count }.by(1)

      expect(agent.reload.active_system_prompt).to eq('New prompt')
    end
  end
end
