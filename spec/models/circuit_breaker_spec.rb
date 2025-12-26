# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CircuitBreaker, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
  end

  describe 'enums' do
    it do
      is_expected.to define_enum_for(:status)
        .with_values(open: 'open', tripped: 'tripped', pending_human: 'pending_human', closed: 'closed')
        .backed_by_column_of_type(:string)
    end
  end

  describe 'validations' do
    it 'validates triggered_by is in TRIGGERS list' do
      breaker = build(:circuit_breaker, triggered_by: 'invalid')
      expect(breaker).not_to be_valid
    end

    it 'allows nil triggered_by' do
      breaker = build(:circuit_breaker, triggered_by: nil)
      expect(breaker).to be_valid
    end

    it 'allows valid triggered_by values' do
      CircuitBreaker::TRIGGERS.each do |trigger|
        breaker = build(:circuit_breaker, triggered_by: trigger)
        expect(breaker).to be_valid
      end
    end
  end

  describe '#trip!' do
    let(:breaker) { create(:circuit_breaker) }

    it 'trips the breaker' do
      breaker.trip!(reason: 'Safety concern', triggered_by: 'safety_flag')

      expect(breaker.reload.tripped?).to be(true)
      expect(breaker.reason).to eq('Safety concern')
    end

    it 'sets pending_human when requires_human is true' do
      breaker.trip!(reason: 'Need approval', triggered_by: 'high_stakes_decision', requires_human: true)

      expect(breaker.reload.pending_human?).to be(true)
      expect(breaker.requires_human).to be(true)
    end
  end

  describe '#approve!' do
    let(:breaker) { create(:circuit_breaker, status: :pending_human, requires_human: true) }

    it 'approves and opens the breaker' do
      breaker.approve!(by: 'admin@example.com')

      expect(breaker.reload.open?).to be(true)
      expect(breaker.human_approved_by).to eq('admin@example.com')
      expect(breaker.human_approved_at).to be_present
    end
  end

  describe '#allows_continuation?' do
    it 'returns true when open' do
      breaker = build(:circuit_breaker, status: :open)
      expect(breaker.allows_continuation?).to be(true)
    end

    it 'returns false when tripped' do
      breaker = build(:circuit_breaker, status: :tripped)
      expect(breaker.allows_continuation?).to be(false)
    end
  end
end
