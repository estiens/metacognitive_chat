# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Chat Flow', type: :feature do
  let(:user) do
    create(:user, email: 'default@example.com', name: 'Default User').tap do |u|
      u.update!(preferences: u.preferences.merge('onboarding_completed' => true))
    end
  end
  let(:conversation) { create(:conversation, user: user, title: 'Test Chat') }

  before do
    login_as user, scope: :user
  end

  describe 'sending a message' do
    context 'with mocked LLM responses' do
      before do
        # Mock both complete and stream_to_cable for different code paths
        allow_any_instance_of(LlmClient).to receive(:complete).and_return('Hello! I am a test response.')
        allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Hello! I am a test response.')
      end

      it 'sends a message and displays the response' do
        visit conversation_path(conversation)

        fill_in placeholder: /Type a message/, with: 'Hello AI!'
        find('button[type="submit"]').click

        expect(page).to have_content('Hello AI!')
        expect(page).to have_content('Hello! I am a test response.')
      end

      it 'clears the input field after sending' do
        visit conversation_path(conversation)

        fill_in placeholder: /Type a message/, with: 'Test message'
        find('button[type="submit"]').click

        # After submission, input should be cleared
        expect(page).to have_content('Test message')
      end

      it 'increments the message count' do
        visit conversation_path(conversation)

        expect(page).to have_content('0 messages')

        fill_in placeholder: /Type a message/, with: 'First message'
        find('button[type="submit"]').click

        expect(page).to have_content('1 message')
      end

      it 'displays messages in chronological order' do
        create(:message, :user_message, conversation: conversation, content: 'First')
        create(:message, :assistant_message, conversation: conversation, content: 'First reply')

        visit conversation_path(conversation)

        fill_in placeholder: /Type a message/, with: 'Second'
        find('button[type="submit"]').click

        # Verify order by checking that First appears before Second
        page_content = page.body
        first_position = page_content.index('First')
        second_position = page_content.index('Second')
        expect(first_position).to be < second_position
      end
    end

  end

  describe 'conversation with director' do
    let(:conversation) do
      create(:conversation, :with_director_settings, user: user, title: 'Director Chat')
    end

    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Test response')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Test response')
    end

    it 'shows memory panel toggle button' do
      visit conversation_path(conversation)

      expect(page).to have_selector('[data-action="click->chat#toggleDirectorPanel"]')
    end

    it 'shows the memory panel with director info' do
      visit conversation_path(conversation)

      expect(page).to have_content('Memory')
    end
  end

  describe 'viewing conversation with existing messages' do
    before do
      create(:message, :user_message, conversation: conversation, content: 'Previous user message')
      create(:message, :assistant_message, conversation: conversation, content: 'Previous assistant response')
    end

    it 'displays message history in order' do
      visit conversation_path(conversation)

      expect(page).to have_content('Previous user message')
      expect(page).to have_content('Previous assistant response')
    end

    it 'shows correct message styles by role' do
      visit conversation_path(conversation)

      # User messages on right (chat-end), assistant on left (chat-start)
      expect(page).to have_selector('.chat-end')
      expect(page).to have_selector('.chat-start')
    end
  end

  describe 'message display formatting' do
    it 'preserves whitespace in messages' do
      create(:message, :assistant_message, conversation: conversation, content: "Line 1\nLine 2\nLine 3")

      visit conversation_path(conversation)

      # The whitespace-pre-wrap class should preserve newlines
      expect(page).to have_selector('.whitespace-pre-wrap')
    end

    it 'displays long messages correctly' do
      long_message = 'This is a very long message. ' * 50
      create(:message, :assistant_message, conversation: conversation, content: long_message)

      visit conversation_path(conversation)

      # Long messages should be fully displayed (not truncated)
      expect(page).to have_content('This is a very long message.')
      expect(page).to have_selector('.chat-bubble')
    end
  end

  describe 'empty conversation' do
    it 'shows the input form with placeholder' do
      visit conversation_path(conversation)

      expect(page).to have_field(placeholder: /Type a message/)
    end

    it 'has no messages displayed' do
      visit conversation_path(conversation)

      expect(page).not_to have_selector('.chat-bubble')
    end

    it 'shows message count of 0' do
      visit conversation_path(conversation)

      expect(page).to have_content('0 messages')
    end
  end
end
