# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MultiPerspectiveQuery, type: :model do
  describe 'validations' do
    it { is_expected.to validate_presence_of(:query_text) }
    it { is_expected.to validate_inclusion_of(:status).in_array(%w[pending processing completed failed]) }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:conversation) }
    it { is_expected.to belong_to(:original_message).class_name('Message').optional }
    it { is_expected.to have_many(:perspective_responses).dependent(:destroy) }
  end

  describe 'scopes' do
    let(:conversation) { create(:conversation) }

    before do
      create(:multi_perspective_query, conversation: conversation, status: 'pending')
      create(:multi_perspective_query, :completed, conversation: conversation)
    end

    it '.pending returns pending queries' do
      expect(MultiPerspectiveQuery.pending.count).to eq(1)
    end

    it '.completed returns completed queries' do
      expect(MultiPerspectiveQuery.completed.count).to eq(1)
    end
  end

  describe '#complete!' do
    let(:query) { create(:multi_perspective_query) }

    it 'updates status and synthesis' do
      query.complete!('Synthesized response')

      expect(query.reload.status).to eq('completed')
      expect(query.synthesis).to eq('Synthesized response')
    end
  end

  describe '#fail!' do
    let(:query) { create(:multi_perspective_query) }

    it 'updates status to failed' do
      query.fail!('Error occurred')

      expect(query.reload.status).to eq('failed')
      expect(query.synthesis).to eq('Error occurred')
    end
  end
end
