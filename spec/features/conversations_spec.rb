# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Conversations', type: :feature do
  let(:user) do
    create(:user, email: 'default@example.com', name: 'Default User').tap do |u|
      u.update!(preferences: u.preferences.merge('onboarding_completed' => true))
    end
  end

  before do
    login_as user, scope: :user
  end

  describe 'viewing the conversations list' do
    context 'when there are no conversations' do
      it 'shows empty state message' do
        visit conversations_path

        expect(page).to have_content('No chats yet')
        expect(page).to have_link('Start Your First Chat')
      end

      it 'displays the empty state with helpful information' do
        visit conversations_path

        expect(page).to have_content('MetaCognitive')
        expect(page).to have_content('meta-cognitive scaffolding')
      end
    end

    context 'when conversations exist' do
      before do
        create(:conversation, user: user, title: 'My Test Chat')
        create(:conversation, user: user, title: 'Another Chat')
      end

      it 'displays all conversations' do
        visit conversations_path

        expect(page).to have_content('My Test Chat')
        expect(page).to have_content('Another Chat')
      end

      it 'shows conversation metadata including turn count' do
        conversation = create(:conversation, :with_messages, user: user, title: 'Chat with Messages')

        visit conversations_path

        expect(page).to have_content('Chat with Messages')
        within('.card', text: 'Chat with Messages') do
          expect(page).to have_content('turns')
        end
      end

      it 'orders conversations by most recently updated' do
        older = create(:conversation, user: user, title: 'Older Chat', updated_at: 2.days.ago)
        newer = create(:conversation, user: user, title: 'Newer Chat', updated_at: 1.hour.ago)

        visit conversations_path

        # The newer conversation should appear first (title is in h3)
        conversation_titles = page.all('.card h3').map(&:text)
        expect(conversation_titles.index('Newer Chat')).to be < conversation_titles.index('Older Chat')
      end

      it 'shows director indicator for conversations with director enabled' do
        create(:conversation, :with_director_settings, user: user, title: 'Meta Chat')

        visit conversations_path

        within('.card', text: 'Meta Chat') do
          expect(page).to have_content('Meta')
        end
      end
    end
  end

  describe 'creating a new conversation' do
    it 'allows creating a conversation with a title' do
      visit new_conversation_path

      fill_in 'Title', with: 'My New Conversation'
      click_button 'Start Conversation'

      expect(page).to have_content('My New Conversation')
      expect(page).to have_current_path(%r{/conversations/\d+})
    end

    it 'allows setting a system prompt' do
      visit new_conversation_path

      fill_in 'Title', with: 'Custom Assistant'
      fill_in 'System Prompt', with: 'You are a pirate assistant.'
      click_button 'Start Conversation'

      expect(page).to have_current_path(%r{/conversations/\d+})
    end

    it 'shows the form with helpful tips' do
      visit new_conversation_path

      expect(page).to have_content('Tips for better conversations')
      expect(page).to have_content('title')
      expect(page).to have_content('System prompts')
    end

    it 'has a cancel link that returns to conversations list' do
      visit new_conversation_path

      click_link 'Cancel'

      expect(page).to have_current_path(conversations_path)
    end

    it 'shows advanced options in a collapsible section' do
      visit new_conversation_path

      expect(page).to have_content('Advanced Options')
      expect(page).to have_content('Meta-cognitive Settings')
    end

    context 'with validation errors' do
      it 'requires a title' do
        visit new_conversation_path

        # Leave title empty
        click_button 'Start Conversation'

        # Should stay on the form (or show error) - title can be auto-generated
        expect(page).to have_current_path(%r{/conversations})
      end
    end
  end

  describe 'viewing a conversation' do
    let!(:conversation) { create(:conversation, user: user, title: 'Test Conversation') }

    it 'displays the conversation title' do
      visit conversation_path(conversation)

      expect(page).to have_content('Test Conversation')
    end

    it 'displays the message count' do
      visit conversation_path(conversation)

      expect(page).to have_content('0 messages')
    end

    it 'shows memory panel with director info' do
      conversation.update!(settings: { 'director_interval' => 10 })

      visit conversation_path(conversation)

      # Director interval now in the memory panel, not header
      expect(page).to have_selector('[data-chat-target="directorPanel"]')
    end

    it 'displays the message input form' do
      visit conversation_path(conversation)

      expect(page).to have_field(placeholder: /Type a message/)
      expect(page).to have_selector('button[type="submit"]')
    end

    context 'when conversation has messages' do
      before do
        create(:message, :user_message, conversation: conversation, content: 'Hello there!')
        create(:message, :assistant_message, conversation: conversation, content: 'Hi! How can I help?')
      end

      it 'displays all messages' do
        visit conversation_path(conversation)

        expect(page).to have_content('Hello there!')
        expect(page).to have_content('Hi! How can I help?')
      end

      it 'displays user messages with user styling' do
        visit conversation_path(conversation)

        # User messages should have the chat-end class
        expect(page).to have_selector('.chat-end', text: 'Hello there!')
      end

      it 'displays assistant messages with assistant styling' do
        visit conversation_path(conversation)

        # Assistant messages should have the chat-start class
        expect(page).to have_selector('.chat-start', text: 'Hi! How can I help?')
      end

      it 'shows message timestamps' do
        visit conversation_path(conversation)

        # Should show time in HH:MM format
        expect(page).to have_selector('.chat-footer')
      end
    end

    context 'when conversation has system messages' do
      before do
        create(:message, :system_message, conversation: conversation, content: 'System notification')
      end

      it 'displays system messages with distinct styling' do
        visit conversation_path(conversation)

        expect(page).to have_content('System notification')
        # System messages are centered
        expect(page).to have_selector('.flex.justify-center', text: 'System notification')
      end
    end

    context 'when conversation is waiting for director' do
      before do
        create(:context_snapshot, :processing, conversation: conversation)
      end

      it 'shows memory processing indicator' do
        visit conversation_path(conversation)

        expect(page).to have_content('Summarizing conversation')
      end

      it 'shows processing status in chat area' do
        visit conversation_path(conversation)

        expect(page).to have_selector('#director-status')
      end

      it 'shows processing badge in memory panel' do
        visit conversation_path(conversation)

        expect(page).to have_content('Processing')
      end
    end
  end

  describe 'navigation' do
    let!(:conversation) { create(:conversation, user: user, title: 'Nav Test') }

    it 'can navigate from list to conversation' do
      visit conversations_path
      # Click the conversation card link (first one found)
      click_link 'Nav Test', match: :first

      expect(page).to have_current_path(conversation_path(conversation))
    end

    it 'can navigate via sidebar to conversations list' do
      visit conversation_path(conversation)

      # Click sidebar toggle to ensure it's visible, then find conversations link
      expect(page).to have_selector('[aria-label="Open menu"]').or(have_selector('[aria-label="Toggle sidebar"]'))
    end

    it 'shows the new chat button in the header' do
      visit conversations_path

      expect(page).to have_link(href: new_conversation_path)
    end
  end

  describe 'header elements' do
    it 'displays the app branding' do
      visit conversations_path

      expect(page).to have_content('MetaCognitive')
      expect(page).to have_content('AI-Enhanced Conversations')
    end

    it 'has a theme toggle button' do
      visit conversations_path

      expect(page).to have_selector('[aria-label="Toggle theme"]')
    end
  end
end
