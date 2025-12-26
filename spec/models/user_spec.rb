# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'validations' do
    subject { build(:user) }

    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:email) }
  end

  describe 'associations' do
    it { is_expected.to have_many(:conversations).dependent(:destroy) }
  end

  describe 'default preferences' do
    let(:user) { User.new(email: 'test@example.com', name: 'Test User') }

    it 'sets default preferences on initialization' do
      expect(user.preferences).to include(
        'default_model' => 'anthropic/claude-3.5-sonnet',
        'auto_compress_context' => true,
        'enable_meta_loops' => true
      )
    end
  end
end
