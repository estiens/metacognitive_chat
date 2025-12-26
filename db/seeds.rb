# frozen_string_literal: true

# Seed system tool definitions
puts 'Seeding tool definitions...'
ToolDefinition.seed_system_tools!
puts "Created #{ToolDefinition.count} tool definitions"

# Create a demo user
puts 'Creating demo user...'
user = User.find_or_create_by!(email: 'demo@example.com') do |u|
  u.name = 'Demo User'
end

# Create a demo conversation with agents
puts 'Creating demo conversation with agents...'
conversation = user.conversations.find_or_create_by!(title: 'Demo Conversation') do |c|
  c.system_prompt = 'You are a helpful coding assistant specializing in Ruby and Rails.'
end

# Setup default agents if not present
if conversation.agents.empty?
  puts 'Setting up agents...'
  conversation.setup_default_agents!(
    actor_model: 'anthropic/claude-3.5-sonnet',
    director_model: 'anthropic/claude-3-haiku'
  )
end

puts 'Seed complete!'
puts "- Users: #{User.count}"
puts "- Conversations: #{Conversation.count}"
puts "- Agents: #{Agent.count}"
puts "- Tool Definitions: #{ToolDefinition.count}"
