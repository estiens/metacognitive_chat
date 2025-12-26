# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AgentInteraction, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:content) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to belong_to(:from_agent).class_name('Agent') }
    it { is_expected.to belong_to(:to_agent).class_name('Agent') }
    it { is_expected.to belong_to(:triggered_by_message).class_name('Message').optional }
    it { is_expected.to belong_to(:tool_run).optional }
  end

  describe 'enums' do
    it do
      is_expected.to define_enum_for(:interaction_type)
        .with_values(note: 0, prompt_adjustment: 1, context_injection: 2, evaluation: 3, revision_request: 4)
    end
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }
    let(:agent1) { create(:agent, conversation: conversation) }
    let(:agent2) { create(:agent, conversation: conversation) }

    before do
      create(:agent_interaction, conversation: conversation, from_agent: agent1, to_agent: agent2, applied: false)
      create(:agent_interaction, :applied, conversation: conversation, from_agent: agent1, to_agent: agent2)
    end

    it '.pending returns unapplied interactions' do
      expect(AgentInteraction.pending.count).to eq(1)
    end

    it '.applied returns applied interactions' do
      expect(AgentInteraction.applied.count).to eq(1)
    end
  end

  describe '#apply!' do
    let(:conversation) { create(:conversation) }
    let(:agent1) { create(:agent, conversation: conversation) }
    let(:agent2) { create(:agent, conversation: conversation) }
    let(:interaction) do
      create(:agent_interaction, :note, conversation: conversation, from_agent: agent1, to_agent: agent2)
    end

    it 'marks the interaction as applied' do
      interaction.apply!

      expect(interaction.reload.applied).to be(true)
      expect(interaction.applied_at).to be_present
    end

    it 'is idempotent' do
      interaction.apply!
      first_applied_at = interaction.applied_at

      interaction.apply!
      expect(interaction.applied_at).to eq(first_applied_at)
    end
  end
end
