# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ToolRun, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:status) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:agent) }
    it { is_expected.to belong_to(:tool_definition) }
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to belong_to(:triggered_by_message).class_name('Message').optional }
  end

  describe 'enums' do
    it { is_expected.to define_enum_for(:status).with_values(pending: 0, running: 1, completed: 2, failed: 3) }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }
    let(:agent) { create(:agent, conversation: conversation) }
    let(:tool) { create(:tool_definition) }

    before do
      create(:tool_run, :completed, agent: agent, tool_definition: tool, conversation: conversation)
      create(:tool_run, :failed, agent: agent, tool_definition: tool, conversation: conversation)
    end

    it '.successful returns completed runs' do
      expect(ToolRun.successful.count).to eq(1)
    end

    it '.failed returns failed runs' do
      expect(ToolRun.failed.count).to eq(1)
    end
  end

  describe '#succeed!' do
    let(:tool_run) { create(:tool_run, :running) }

    it 'marks as completed with output' do
      tool_run.succeed!({ result: 'done' })

      expect(tool_run.reload.completed?).to be(true)
      expect(tool_run.output).to eq({ 'result' => 'done' })
      expect(tool_run.completed_at).to be_present
    end
  end

  describe '#fail!' do
    let(:tool_run) { create(:tool_run, :running) }

    it 'marks as failed with error' do
      tool_run.fail!('Something broke')

      expect(tool_run.reload.failed?).to be(true)
      expect(tool_run.error).to eq('Something broke')
    end
  end
end
