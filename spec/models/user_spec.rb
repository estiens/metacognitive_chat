# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'validations' do
    subject { build(:user) }

    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
  end

  describe 'associations' do
    it { is_expected.to have_many(:conversations).dependent(:destroy) }
  end

  describe 'default preferences' do
    let(:user) { User.new(email: 'test@example.com', name: 'Test User', password: 'password123') }

    it 'sets default preferences on initialization' do
      expect(user.preferences).to include(
        'default_model' => ModelsConfig.default_actor_model,
        'default_director_model' => ModelsConfig.default_director_model,
        'default_chat_type' => 'director',
        'onboarding_completed' => false
      )
    end
  end

  describe 'onboarding' do
    let(:user) { create(:user) }

    it 'returns false when onboarding not completed' do
      expect(user.onboarding_completed?).to be false
    end

    it 'returns true when onboarding is completed' do
      user.update!(preferences: user.preferences.merge('onboarding_completed' => true))
      expect(user.onboarding_completed?).to be true
    end
  end

  describe 'roles' do
    it 'defaults to regular role' do
      user = create(:user)
      expect(user.regular?).to be true
    end

    it 'can be set to admin' do
      user = create(:user, :admin)
      expect(user.admin?).to be true
    end
  end
end
