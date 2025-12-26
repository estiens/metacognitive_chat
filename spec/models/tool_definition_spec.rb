# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ToolDefinition, type: :model do
  describe 'validations' do
    subject { build(:tool_definition) }

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:parameters_schema) }
    it { is_expected.to validate_uniqueness_of(:name) }
  end

  describe 'associations' do
    it { is_expected.to have_many(:tool_runs).dependent(:restrict_with_error) }
    it { is_expected.to have_many(:tool_executions).dependent(:restrict_with_error) }
  end

  describe 'enums' do
    it { is_expected.to define_enum_for(:category).with_values(orchestration: 0, analysis: 1, external: 2, custom: 3) }
  end

  describe 'scopes' do
    before do
      create(:tool_definition, enabled: true)
      create(:tool_definition, :disabled)
      create(:tool_definition, :system_tool)
    end

    it '.enabled returns only enabled tools' do
      expect(ToolDefinition.enabled.count).to eq(2)
    end

    it '.system_tools returns only system tools' do
      expect(ToolDefinition.system_tools.count).to eq(1)
    end
  end

  describe '.seed_system_tools!' do
    it 'creates system tools from SYSTEM_TOOLS constant' do
      expect do
        ToolDefinition.seed_system_tools!
      end.to change { ToolDefinition.count }.by(ToolDefinition::SYSTEM_TOOLS.count)
    end

    it 'is idempotent' do
      ToolDefinition.seed_system_tools!
      expect do
        ToolDefinition.seed_system_tools!
      end.not_to(change { ToolDefinition.count })
    end
  end
end
