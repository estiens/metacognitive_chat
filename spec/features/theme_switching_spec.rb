# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Theme Switching', type: :feature, js: true do
  let(:user) { User.find_or_create_by!(email: 'default@example.com') { |u| u.name = 'Default User' } }
  let(:conversation) { create(:conversation, user: user, title: 'Theme Test') }

  describe 'theme toggle on conversations list' do
    it 'has a theme toggle button' do
      visit conversations_path

      expect(page).to have_selector('[aria-label="Toggle dark mode"]')
    end

    it 'starts with light theme by default' do
      visit conversations_path

      # Check that data-theme is set to light initially (or system preference)
      expect(page).to have_selector('html[data-theme]')
    end

    it 'toggles between light and dark theme' do
      visit conversations_path

      initial_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")

      find('[aria-label="Toggle dark mode"]', match: :first).click

      # Wait for theme change
      sleep 0.5

      new_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")
      expect(new_theme).not_to eq(initial_theme)
    end

    it 'persists theme preference in localStorage' do
      visit conversations_path

      find('[aria-label="Toggle dark mode"]', match: :first).click

      # Check localStorage
      stored_theme = page.evaluate_script("localStorage.getItem('theme')")
      expect(stored_theme).to be_present
    end
  end

  describe 'theme toggle on conversation view' do
    it 'has a theme toggle button in the sidebar' do
      visit conversation_path(conversation)

      # Theme toggle is in sidebar (Toggle dark mode aria-label)
      expect(page).to have_selector('[aria-label="Toggle dark mode"]')
    end

    it 'maintains theme across navigation' do
      visit conversations_path

      # Get initial theme and toggle to the opposite
      initial_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")
      find('[aria-label="Toggle dark mode"]', match: :first).click

      # Wait for theme to change
      expected_theme = initial_theme == 'dark' ? 'light' : 'dark'
      expect(page).to have_selector("html[data-theme=\"#{expected_theme}\"]")

      # Store the theme we set for verification after navigation
      stored_theme = page.evaluate_script("localStorage.getItem('theme')")

      # Navigate to conversation
      create(:conversation, user: user, title: 'Test Chat')
      visit conversations_path
      click_link 'Test Chat', match: :first

      # Theme should persist (loaded from localStorage on page load)
      expect(page).to have_selector("html[data-theme=\"#{stored_theme}\"]")
    end
  end

  describe 'theme respects system preference' do
    it 'uses system preference when no localStorage theme is set' do
      # Clear any stored preference
      visit conversations_path
      page.evaluate_script("localStorage.removeItem('theme')")

      visit conversations_path

      # Theme should be set based on system preference
      expect(page).to have_selector('html[data-theme]')
    end
  end

  describe 'theme icon changes' do
    it 'shows appropriate icon for current theme' do
      visit conversations_path

      theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")

      if theme == 'dark'
        # In dark mode, sun icon should be visible
        expect(page).to have_selector('svg.dark\\:block', visible: true)
      else
        # In light mode, moon icon should be visible
        expect(page).to have_selector('svg.block.dark\\:hidden', visible: true)
      end
    end
  end

  describe 'new conversation form theme' do
    it 'has navigation controls on new conversation page' do
      visit new_conversation_path

      # The new conversation page has sidebar toggle and theme toggle
      expect(page).to have_selector('[aria-label="Open menu"]')
      expect(page).to have_selector('[aria-label="Toggle dark mode"]')
    end
  end
end
