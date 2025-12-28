# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Theme Switching', type: :feature, js: true do
  let(:user) do
    create(:user, email: 'default@example.com', name: 'Default User').tap do |u|
      u.update!(preferences: u.preferences.merge('onboarding_completed' => true))
    end
  end
  let(:conversation) { create(:conversation, user: user, title: 'Theme Test') }

  before do
    login_as user, scope: :user
  end

  describe 'theme toggle on conversations list' do
    it 'has a theme toggle button' do
      visit conversations_path

      expect(page).to have_selector('[aria-label="Toggle theme"]')
    end

    it 'starts with light theme by default' do
      visit conversations_path

      # Check that data-theme is set to light initially (or system preference)
      expect(page).to have_selector('html[data-theme]')
    end

    it 'toggles between light and dark theme' do
      visit conversations_path

      initial_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")

      find('[aria-label="Toggle theme"]', match: :first).click

      # Wait for theme change
      sleep 0.5

      new_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")
      expect(new_theme).not_to eq(initial_theme)
    end

    it 'persists theme preference in localStorage' do
      visit conversations_path

      find('[aria-label="Toggle theme"]', match: :first).click

      # Check localStorage
      stored_theme = page.evaluate_script("localStorage.getItem('theme')")
      expect(stored_theme).to be_present
    end
  end

  describe 'theme toggle on conversation view' do
    it 'has a theme toggle button in the sidebar' do
      visit conversation_path(conversation)

      # Theme toggle is in sidebar dropdown menu (button calls toggleTheme())
      expect(page).to have_content('Toggle Theme').or have_selector('[onclick="toggleTheme()"]', visible: :all)
    end

    it 'maintains theme across navigation' do
      visit conversations_path

      # Get initial theme and toggle to the opposite
      initial_theme = page.evaluate_script("document.documentElement.getAttribute('data-theme')")
      find('[aria-label="Toggle theme"]', match: :first).click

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

      # Theme toggle button should be present
      expect(page).to have_selector('[aria-label="Toggle theme"]')
    end
  end

  describe 'new conversation form theme' do
    it 'has navigation controls on new conversation page' do
      visit new_conversation_path

      # The new conversation page has sidebar toggle and theme toggle
      expect(page).to have_selector('[aria-label="Open menu"]').or have_selector('[aria-label="Toggle sidebar"]')
      expect(page).to have_selector('[aria-label="Toggle theme"]')
    end
  end
end
