# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A Rails 8 API for LLM conversations with meta-cognitive scaffolding. Built on the `open_router_enhanced` gem.

**Core Innovation**: Director service runs every N turns to compress context and provide steering, enabling long conversations without token bloat.

## Common Commands

```bash
# Development server (starts Rails, Tailwind, esbuild, Sidekiq)
bin/dev

# Tests
bundle exec rspec                           # Full suite
bundle exec rspec spec/models/              # Model specs only
bundle exec rspec spec/models/conversation_spec.rb:42  # Single line

# Linting
bundle exec rubocop
bundle exec rubocop -a                      # Auto-fix

# Database
rails db:migrate
rails db:reset                              # Drop, create, migrate, seed

# Console
rails console
```

## Environment Setup

Required environment variables (see `.env.example`):
- `OPENROUTER_API_KEY` - OpenRouter API key
- `REDIS_URL` - Redis connection for Sidekiq

## Architecture

### Core Flow

```
Turn 1-4: Actor handles chat normally
Turn 5:   Director runs async → compresses history → creates ContextSnapshot
Turn 6+:  Actor uses [preamble] + [recent N messages] + [new message]
```

### Primitives (Service Layer)

| Primitive | Blocking | Purpose |
|-----------|----------|---------|
| **ActorService** | Yes | User-facing chat, main LLM call |
| **DirectorService** | Yes (async via Sidekiq) | Context compression every N turns |
| **AdjunctService** | Configurable | Observers (fire-and-forget) or Injectors (blocking) |
| **ToolCoordinatorService** | Yes | Executes tool calls |
| **CircuitBreakerService** | Yes | Safety guard, human-in-the-loop |

### Key Abstractions

- **ConversationFacade** (`app/services/conversation_facade.rb`): Clean API wrapper for all conversation operations. Accessed via `conversation.facade` or delegates like `conversation.chat("Hello")`.

- **LlmClient** (`app/services/llm_client.rb`): Centralized LLM interaction layer wrapping OpenRouter. Supports `complete`, `complete_json`, `stream`, and `stream_to_cable`.

- **ConversationContext** (`app/models/concerns/conversation_context.rb`): Concern handling context building for Actor (preamble + recent + new) and Director (all since last compression).

- **ChatChannel** (`app/channels/chat_channel.rb`): ActionCable channel for real-time streaming. Broadcasts `chunk`, `complete`, `director_started`, `director_completed`, `error` events.

### Models Hierarchy

```
User
 └→ Conversation
     ├→ Message (role: user/assistant/system/tool)
     ├→ ContextSnapshot (Director output)
     ├→ Adjunct → AdjunctOutput
     ├→ Agent → ToolRun, PromptVersion, AgentInteraction
     ├→ CircuitBreaker
     ├→ ConversationError
     ├→ UsageLog
     └→ MultiPerspectiveQuery → PerspectiveResponse

LlmConfig (model definitions)
ToolDefinition (available tools)
MetaLoop → MetaAnalysis
```

### Background Jobs

Jobs run via Sidekiq:
- **DirectorJob**: Context compression (triggered by ActorService after N turns)
- **AdjunctJob**: Observer/injector execution
- **ChatResponseJob**: Async chat processing
- **MultiPerspectiveJob**: Parallel model queries

## Development Patterns

### Default Model

Use `google/gemini-3-flash-preview` for cheap, fast operations.

### Enum Syntax (Rails 8)

```ruby
# Correct
enum :status, { pending: 0, completed: 1 }

# Wrong (old syntax)
enum status: { pending: 0, completed: 1 }
```

### Settings via JSONB

```ruby
conversation.update_settings!(
  'director_interval' => 5,
  'actor_model' => 'google/gemini-3-flash-preview'
)
```

### ServiceResult Pattern

Services return `ServiceResult` objects for consistent error handling:

```ruby
result = ActorService.new(conversation).chat(content)
if result.success?
  result.data[:assistant_message]
else
  result.error  # Error message
  result.metadata  # { blocked: true, status: :pending_director, ... }
end
```

### Adjunct Types

- **Observers**: archivist, analyst, tagger, summarizer, extractor (fire-and-forget)
- **Injectors**: memory_retriever, fact_checker (blocking, modify context)

## Testing

Factories in `spec/factories/`. VCR for HTTP recording (`spec/support/vcr.rb`).

Feature specs use Capybara with Selenium.
