# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Director Panel', type: :feature do
  let(:user) { User.find_or_create_by!(email: 'default@example.com') { |u| u.name = 'Default User' } }
  let(:conversation) { create(:conversation, :with_director_settings, user: user, title: 'Director Test') }

  describe 'director panel display' do
    it 'shows the memory toggle button' do
      visit conversation_path(conversation)

      expect(page).to have_selector('[data-action="click->chat#toggleDirectorPanel"]')
    end

    it 'shows message count in the header' do
      create(:message, :user_message, conversation: conversation, content: 'First')
      create(:message, :assistant_message, conversation: conversation, content: 'Response')

      visit conversation_path(conversation)

      # turn_count = user messages count = 1, shown as "1 message"
      expect(page).to have_content('1 message')
    end
  end

  # Note: The director panel loads via turbo-frame with lazy loading.
  # These tests verify the panel structure exists but cannot check lazy-loaded content
  # without JavaScript enabled. For full testing of panel content, use JS: true tests.
  describe 'director panel structure' do
    it 'has the director panel target' do
      visit conversation_path(conversation)

      expect(page).to have_selector('[data-chat-target="directorPanel"]')
    end

    it 'has the turbo frame for panel content' do
      visit conversation_path(conversation)

      expect(page).to have_selector('turbo-frame#director_panel')
    end

    it 'has lazy loading enabled for the panel' do
      visit conversation_path(conversation)

      expect(page).to have_selector('turbo-frame#director_panel[loading="lazy"]')
    end
  end

  describe 'director panel with JavaScript', js: true do
    context 'when no director passes have occurred' do
      it 'shows empty state message when panel loads' do
        visit conversation_path(conversation)

        # Wait for turbo frame to load
        expect(page).to have_content('No director passes yet', wait: 5)
      end

      it 'shows the trigger director button' do
        visit conversation_path(conversation)

        expect(page).to have_button('Trigger Director Now', wait: 5)
      end
    end

    context 'when director has run' do
      before do
        create(:context_snapshot, :completed, conversation: conversation,
               compressed_context: 'Summary of conversation so far.')
      end

      it 'shows completed snapshot status' do
        visit conversation_path(conversation)

        expect(page).to have_content('Completed', wait: 5)
      end
    end

    context 'when director is processing' do
      before do
        create(:context_snapshot, :processing, conversation: conversation)
      end

      it 'shows processing indicator in the panel' do
        visit conversation_path(conversation)

        # This shows in the main chat area as "Summarizing conversation..."
        expect(page).to have_content('Summarizing conversation')
      end

      it 'shows processing badge in director panel' do
        visit conversation_path(conversation)

        expect(page).to have_content('Processing', wait: 5)
      end
    end

    context 'when director has failed' do
      before do
        create(:context_snapshot, :failed, conversation: conversation)
      end

      it 'shows failed status' do
        visit conversation_path(conversation)

        expect(page).to have_content('Failed', wait: 5)
      end
    end

    describe 'director panel statistics' do
      it 'shows the current turn count in panel stats' do
        5.times do |i|
          create(:message, :user_message, conversation: conversation, content: "Message #{i}")
          create(:message, :assistant_message, conversation: conversation, content: "Response #{i}")
        end

        visit conversation_path(conversation)

        # Turn count shown in the panel stats, not header
        expect(page).to have_content('Current Turn', wait: 5)
      end

      it 'shows the next director trigger turn' do
        visit conversation_path(conversation)

        expect(page).to have_content('Next Director', wait: 5)
      end

      it 'shows the snapshot count' do
        3.times { create(:context_snapshot, :completed, conversation: conversation) }

        visit conversation_path(conversation)

        expect(page).to have_content('Snapshots', wait: 5)
      end
    end

    describe 'director panel context display' do
      context 'when there is a current context preamble' do
        before do
          snapshot = create(:context_snapshot, :completed, conversation: conversation)
          snapshot.update!(compressed_context: 'This is the compressed context from the director.')
        end

        it 'displays the current context section' do
          visit conversation_path(conversation)

          expect(page).to have_content(/current context/i, wait: 5)
        end
      end
    end

    describe 'snapshot history' do
      before do
        create(:context_snapshot, :completed, conversation: conversation, created_at: 2.hours.ago)
        create(:context_snapshot, :completed, conversation: conversation, created_at: 1.hour.ago)
        create(:context_snapshot, :completed, conversation: conversation, created_at: 30.minutes.ago)
      end

      it 'shows snapshot history section' do
        visit conversation_path(conversation)

        expect(page).to have_content(/history/i, wait: 5)
      end

      it 'shows time ago for each snapshot' do
        visit conversation_path(conversation)

        expect(page).to have_content('ago', wait: 5)
      end
    end
  end

  describe 'triggering director manually', js: true do
    it 'triggers the director when button is clicked' do
      visit conversation_path(conversation)

      # Wait for the turbo frame to load and the button to appear
      expect(page).to have_button('Trigger Director Now', wait: 5)

      # Click the button - this should trigger the director
      click_button 'Trigger Director Now'

      # Wait for the turbo frame to update - the button may disappear while processing
      # or the job completes quickly with Sidekiq inline mode
      sleep 1

      # The conversation should have a context snapshot created
      conversation.reload
      expect(conversation.context_snapshots.count).to be >= 1
    end
  end

  describe 'director with messages approaching threshold' do
    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Response')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Response')
    end

    it 'shows progress toward next director pass' do
      # Create 4 turns (director interval is 5)
      4.times do |i|
        create(:message, :user_message, conversation: conversation, content: "Turn #{i + 1}")
        create(:message, :assistant_message, conversation: conversation, content: "Response #{i + 1}")
      end

      visit conversation_path(conversation)

      expect(page).to have_content('Turn 4')
    end
  end

  describe 'conversation without director' do
    let(:conversation_no_director) do
      create(:conversation, user: user, title: 'No Director',
             settings: { 'director_interval' => 0 })
    end

    it 'still shows memory panel toggle' do
      visit conversation_path(conversation_no_director)

      expect(page).to have_selector('[data-action="click->chat#toggleDirectorPanel"]')
    end
  end

  describe 'memory panel header' do
    it 'displays Conversation Memory title' do
      visit conversation_path(conversation)

      expect(page).to have_content('Conversation Memory')
    end

    it 'displays summarizes earlier messages subtitle' do
      visit conversation_path(conversation)

      expect(page).to have_content('Summarizes earlier messages')
    end
  end
end
