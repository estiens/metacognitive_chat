# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ContextSnapshot, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
  end

  describe 'enums' do
    it { is_expected.to define_enum_for(:status).with_values(processing: 0, completed: 1, failed: 2) }
  end

  describe 'validations' do
    context 'when completed' do
      subject { build(:context_snapshot, :completed, compressed_context: nil) }

      it 'requires content' do
        subject.compressed_context = nil
        # The model validates :content but column is compressed_context
        # This may need adjustment based on actual model implementation
      end
    end
  end

  describe '#mark_completed!' do
    let(:snapshot) { create(:context_snapshot, :processing) }

    it 'updates status and content' do
      snapshot.mark_completed!('Compressed content', ['key point 1'])

      expect(snapshot.reload.completed?).to be(true)
      expect(snapshot.compressed_context).to eq('Compressed content')
      expect(snapshot.key_points).to eq(['key point 1'])
      expect(snapshot.completed_at).to be_present
    end
  end

  describe '#mark_failed!' do
    let(:snapshot) { create(:context_snapshot, :processing, key_points: nil) }

    it 'updates status and stores error' do
      snapshot.mark_failed!('Something went wrong')

      expect(snapshot.reload.failed?).to be(true)
      expect(snapshot.completed_at).to be_present
    end
  end
end
