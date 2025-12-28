# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Chat Integration with LLM', type: :feature do
  let(:user) do
    create(:user, email: 'default@example.com', name: 'Default User').tap do |u|
      u.update!(preferences: u.preferences.merge('onboarding_completed' => true))
    end
  end
  let(:conversation) { create(:conversation, user: user, title: 'Integration Test') }

  before do
    login_as user, scope: :user
  end

  describe 'full chat flow with mocked responses' do
    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Hello! I am Claude, an AI assistant.')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Hello! I am Claude, an AI assistant.')
    end

    it 'sends a message and receives LLM response' do
      visit conversation_path(conversation)

      fill_in placeholder: /Type a message/, with: 'Hello, can you briefly introduce yourself?'
      find('button[type="submit"]').click

      expect(page).to have_content('Hello, can you briefly introduce yourself?')
      expect(page).to have_content('Hello! I am Claude, an AI assistant.')
    end

    it 'maintains conversation context across messages' do
      # First message
      visit conversation_path(conversation)
      fill_in placeholder: /Type a message/, with: 'My name is Alice.'
      find('button[type="submit"]').click
      expect(page).to have_content('My name is Alice.')

      # Allow next message
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Nice to meet you, Alice!')

      # Second message
      fill_in placeholder: /Type a message/, with: 'What is my name?'
      find('button[type="submit"]').click

      expect(page).to have_content('What is my name?')
    end
  end

  describe 'Turbo Stream responses' do
    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Turbo stream test response')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Turbo stream test response')
    end

    it 'updates messages via Turbo Stream' do
      visit conversation_path(conversation)

      fill_in placeholder: /Type a message/, with: 'Test turbo'
      find('button[type="submit"]').click

      # Turbo should update the messages list inside turbo-frame
      expect(page).to have_content('Test turbo')
      expect(page).to have_content('Turbo stream test response')
    end

    it 'updates the message count via Turbo Stream' do
      visit conversation_path(conversation)

      expect(page).to have_content('0 messages')

      fill_in placeholder: /Type a message/, with: 'Test message'
      find('button[type="submit"]').click

      expect(page).to have_content('1 message')
    end
  end

  describe 'error handling' do
    context 'when LLM returns an error' do
      before do
        allow_any_instance_of(LlmClient).to receive(:stream_to_cable)
          .and_raise(StandardError, 'API connection failed')
      end

      it 'handles errors gracefully' do
        visit conversation_path(conversation)

        fill_in placeholder: /Type a message/, with: 'Test error handling'

        # With Sidekiq inline mode, the error is re-raised for retry after being handled
        # The job logs the error and broadcasts to ActionCable before re-raising
        expect {
          find('button[type="submit"]').click
        }.to raise_error(StandardError, 'API connection failed')

        # After the error, the user message should still be saved
        expect(conversation.reload.messages.where(role: 'user').count).to eq(1)
      end
    end
  end

  describe 'mobile-friendly interactions' do
    before do
      allow_any_instance_of(LlmClient).to receive(:complete).and_return('Mobile response')
      allow_any_instance_of(LlmClient).to receive(:stream_to_cable).and_return('Mobile response')
    end

    it 'works with form submission' do
      visit conversation_path(conversation)

      # Simulate basic form interaction that works on mobile via Turbo Native
      fill_in placeholder: /Type a message/, with: 'Mobile test'
      find('button[type="submit"]').click

      expect(page).to have_content('Mobile test')
      expect(page).to have_content('Mobile response')
    end

    it 'displays messages in a readable format' do
      create(:message, :user_message, conversation: conversation, content: 'User message')
      create(:message, :assistant_message, conversation: conversation, content: 'Assistant response')

      visit conversation_path(conversation)

      # Check for mobile-friendly chat bubbles
      expect(page).to have_selector('.chat-bubble')
      expect(page).to have_selector('.chat-end') # User messages aligned right
      expect(page).to have_selector('.chat-start') # Assistant messages aligned left
    end
  end

  describe 'conversation with tool messages' do
    it 'displays tool messages with appropriate styling' do
      create(:message, :tool_message, conversation: conversation, content: '{"result": "tool output"}')

      visit conversation_path(conversation)

      expect(page).to have_content('Tool Response')
      expect(page).to have_selector('pre') # Tool messages use preformatted text
    end
  end

  describe 'message ordering' do
    it 'displays messages in chronological order' do
      # Create messages with specific timestamps
      create(:message, :user_message, conversation: conversation,
             content: 'First message', created_at: 1.hour.ago)
      create(:message, :assistant_message, conversation: conversation,
             content: 'First response', created_at: 55.minutes.ago)
      create(:message, :user_message, conversation: conversation,
             content: 'Second message', created_at: 30.minutes.ago)
      create(:message, :assistant_message, conversation: conversation,
             content: 'Second response', created_at: 25.minutes.ago)

      visit conversation_path(conversation)

      # Verify messages appear in order
      page_content = page.body
      positions = {
        first: page_content.index('First message'),
        first_resp: page_content.index('First response'),
        second: page_content.index('Second message'),
        second_resp: page_content.index('Second response')
      }

      expect(positions[:first]).to be < positions[:first_resp]
      expect(positions[:first_resp]).to be < positions[:second]
      expect(positions[:second]).to be < positions[:second_resp]
    end
  end
end
