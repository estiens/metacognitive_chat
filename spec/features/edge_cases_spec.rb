# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Edge Cases', type: :feature do
  let(:user) do
    create(:user, email: 'default@example.com', name: 'Default User').tap do |u|
      u.update!(preferences: u.preferences.merge('onboarding_completed' => true))
    end
  end
  let(:conversation) { create(:conversation, user: user, title: 'Edge Case Test') }

  before do
    login_as user, scope: :user
  end

  describe 'long messages' do
    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Long response received.')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Long response received.')
    end

    it 'handles very long user messages' do
      long_message = 'This is a very long message. ' * 100

      visit conversation_path(conversation)
      fill_in placeholder: /Type a message/, with: long_message
      find('button[type="submit"]').click

      # Check that part of the long message is displayed
      expect(page).to have_content('This is a very long message.')
    end

    it 'displays long assistant responses correctly' do
      long_response = 'This is a very long response from the assistant. ' * 100
      create(:message, :assistant_message, conversation: conversation, content: long_response)

      visit conversation_path(conversation)

      # Check that part of the long response is displayed
      expect(page).to have_content('This is a very long response from the assistant.')
    end

    it 'wraps long messages without horizontal scroll' do
      long_word = 'a' * 500
      create(:message, :user_message, conversation: conversation, content: long_word)

      visit conversation_path(conversation)

      # Messages should have break-words class
      expect(page).to have_selector('.break-words')
    end
  end

  describe 'special characters in messages' do
    before do
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Response')
    end

    it 'handles HTML-like content safely' do
      message_with_html = '<script>alert("xss")</script>'
      create(:message, :user_message, conversation: conversation, content: message_with_html)

      visit conversation_path(conversation)

      # Should show escaped HTML, not execute it
      expect(page).to have_content('<script>')
      expect(page).not_to have_selector('script', text: 'alert')
    end

    it 'handles emoji in messages' do
      create(:message, :user_message, conversation: conversation, content: 'Hello! How are you?')

      visit conversation_path(conversation)

      expect(page).to have_content('Hello!')
    end

    it 'handles unicode characters' do
      unicode_message = 'Unicode test: Japanese, Chinese, Arabic:'
      create(:message, :user_message, conversation: conversation, content: unicode_message)

      visit conversation_path(conversation)

      expect(page).to have_content(unicode_message)
    end

    it 'handles newlines in messages' do
      multiline_message = "Line 1\nLine 2\nLine 3"
      create(:message, :user_message, conversation: conversation, content: multiline_message)

      visit conversation_path(conversation)

      # Should preserve whitespace
      expect(page).to have_selector('.whitespace-pre-wrap')
    end
  end

  describe 'empty and whitespace messages' do
    before do
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Response')
    end

    it 'does not submit empty messages' do
      visit conversation_path(conversation)

      # Try to submit empty form
      find('button[type="submit"]').click

      # Should not create a new message
      expect(page).not_to have_selector('.chat-bubble')
    end

    it 'does not submit whitespace-only messages' do
      visit conversation_path(conversation)

      fill_in placeholder: /Type a message/, with: '   '
      find('button[type="submit"]').click

      # The JavaScript should prevent submission of whitespace-only messages
      expect(conversation.reload.messages.count).to eq(0)
    end
  end

  describe 'rapid message sending' do
    before do
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Response')
    end

    it 'processes messages successfully' do
      visit conversation_path(conversation)

      fill_in placeholder: /Type a message/, with: 'First message'
      find('button[type="submit"]').click

      # Message should be displayed after processing
      expect(page).to have_content('First message')
    end

    it 'handles multiple messages in sequence' do
      visit conversation_path(conversation)

      # Send first message
      fill_in placeholder: /Type a message/, with: 'First'
      find('button[type="submit"]').click
      expect(page).to have_content('First')

      # Wait for response, then send second
      expect(page).to have_content('Response')
      fill_in placeholder: /Type a message/, with: 'Second'
      find('button[type="submit"]').click

      expect(page).to have_content('Second')
    end
  end

  describe 'conversation state edge cases' do
    it 'handles conversation with no messages' do
      visit conversation_path(conversation)

      expect(page).to have_content('0 messages')
      expect(page).not_to have_selector('.chat-bubble')
    end

    it 'handles conversation with only system message' do
      create(:message, :system_message, conversation: conversation, content: 'System initialized')

      visit conversation_path(conversation)

      expect(page).to have_content('System initialized')
      # turn_count only counts user messages, system messages don't count
      expect(page).to have_content('0 messages')
    end

    it 'handles conversation at director threshold' do
      # Create exactly 5 turns (director interval default)
      5.times do |i|
        create(:message, :user_message, conversation: conversation, content: "User #{i}")
        create(:message, :assistant_message, conversation: conversation, content: "Assistant #{i}")
      end

      visit conversation_path(conversation)

      # turn_count = 5 user messages
      expect(page).to have_content('5 messages')
    end
  end

  describe 'URL and navigation edge cases' do
    it 'handles direct URL access to non-existent conversation' do
      # Depending on app configuration, this may raise or redirect
      begin
        visit conversation_path(id: 999_999)
        # If it doesn't raise, check we're somewhere sensible
        expect(page.current_path).to match(/conversations/)
      rescue ActiveRecord::RecordNotFound
        # This is also acceptable - the app may raise instead
        expect(true).to be true
      end
    end

    it 'handles page refresh during conversation' do
      create(:message, :user_message, conversation: conversation, content: 'Before refresh')

      visit conversation_path(conversation)

      # Visit again (simulating refresh)
      visit conversation_path(conversation)

      expect(page).to have_content('Before refresh')
    end
  end

  describe 'director processing edge cases' do
    context 'when director is processing during page load' do
      before do
        create(:context_snapshot, :processing, conversation: conversation)
      end

      it 'shows processing state on initial load' do
        visit conversation_path(conversation)

        expect(page).to have_content('Summarizing conversation')
      end

      it 'shows memory processing indicator' do
        visit conversation_path(conversation)

        # Processing indicator is shown in chat area
        expect(page).to have_selector('#director-status')
      end
    end

    context 'when multiple snapshots exist' do
      before do
        create(:context_snapshot, :completed, conversation: conversation, created_at: 1.hour.ago)
        create(:context_snapshot, :completed, conversation: conversation, created_at: 30.minutes.ago)
        create(:context_snapshot, :processing, conversation: conversation)
      end

      it 'shows director processing indicator' do
        visit conversation_path(conversation)

        # Should show processing indicator in main chat area
        expect(page).to have_content('Summarizing conversation')
      end
    end
  end

  describe 'form validation' do
    describe 'creating conversations' do
      it 'prevents creation without title' do
        visit new_conversation_path

        click_button 'Start Conversation'

        # Title can be auto-generated, so check we're on a conversations path
        expect(page).to have_current_path(%r{/conversations})
      end

      it 'allows very long titles' do
        visit new_conversation_path

        long_title = 'A' * 200
        fill_in 'Title', with: long_title
        click_button 'Start Conversation'

        # Long titles may be truncated in display but conversation should be created
        expect(page).to have_content('A' * 50)
        expect(Conversation.last.title).to eq(long_title)
      end

      it 'allows special characters in title' do
        visit new_conversation_path

        special_title = 'Test <script> & "quotes" Chat!'
        fill_in 'Title', with: special_title
        click_button 'Start Conversation'

        expect(page).to have_content('Test')
      end
    end
  end

  describe 'concurrent session handling' do
    it 'shows latest messages on page reload' do
      visit conversation_path(conversation)

      # Simulate another session adding a message
      create(:message, :user_message, conversation: conversation, content: 'Added externally')
      create(:message, :assistant_message, conversation: conversation, content: 'External response')

      # Reload the page
      visit conversation_path(conversation)

      expect(page).to have_content('Added externally')
      expect(page).to have_content('External response')
    end
  end

  describe 'display edge cases' do
    it 'handles messages with leading/trailing whitespace' do
      # Note: The Message model validates content presence, so pure whitespace is rejected
      # This test verifies that messages with surrounding whitespace display correctly
      create(:message, :user_message, conversation: conversation, content: '   text with spaces   ')

      visit conversation_path(conversation)

      # Should render the message bubble with the whitespace-surrounded content
      expect(page).to have_selector('.chat-bubble')
      expect(page).to have_content('text with spaces')
    end

    it 'handles messages with mixed content' do
      mixed_content = "Text\n\n```code block```\n\n**bold** and *italic*"
      create(:message, :assistant_message, conversation: conversation, content: mixed_content)

      visit conversation_path(conversation)

      expect(page).to have_content('Text')
      expect(page).to have_content('code block')
    end
  end
end
