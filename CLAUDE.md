# MetaCognitive Chat - Claude Instructions

## Project Overview
A Rails 8 API for LLM conversations with meta-cognitive scaffolding. Built on `open_router_enhanced` gem.

**Core Innovation**: Director service runs every N turns to compress context and provide steering, enabling long conversations without token bloat.

## Tech Stack
- Ruby 4.0.0-preview3, Rails 8.1
- PostgreSQL, Redis, Sidekiq
- RSpec, FactoryBot, Faker

## Key Concepts

### Primitives
Encapsulated agents with distinct responsibilities:

| Primitive | Blocking | Purpose |
|-----------|----------|---------|
| **Actor** | Yes | User-facing chat, main LLM call |
| **Director** | Yes (async) | Context compression every N turns |
| **Adjunct** | Depends | Observers (non-blocking) or Injectors (blocking) |
| **ToolCoordinator** | Yes | Executes tool calls |
| **CircuitBreaker** | Yes | Safety guard, human-in-the-loop |

### Conversation Flow
```
Turn 1-4: Actor handles chat normally
Turn 5:   Director runs async → compresses history → creates ContextSnapshot
Turn 6+:  Actor uses [preamble] + [recent N messages] + [new message]
```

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

### Facade Pattern
Conversation delegates to ConversationFacade for clean API:
```ruby
conversation.chat("Hello")           # Actor handles
conversation.retry_last              # MessageOperations
conversation.usage_summary           # UsageLog aggregation
```

### Settings via JSONB
```ruby
conversation.update_settings!(
  'director_interval' => 5,
  'actor_model' => 'google/gemini-3-flash-preview'
)
```

### Adjunct Types
- **Observers**: archivist, analyst, tagger, summarizer, extractor (fire-and-forget)
- **Injectors**: memory_retriever, fact_checker (blocking, modify context)

## Testing

Run specs:
```bash
bundle exec rspec
```

Factories in `spec/factories/`. All models have factories.

## File Locations

| What | Where |
|------|-------|
| Models | `app/models/` |
| Services | `app/services/` |
| Concerns | `app/models/concerns/` |
| Jobs | `app/jobs/` |
| Factories | `spec/factories/` |
| Model Specs | `spec/models/` |

## Important Files
- `app/models/conversation.rb` - Main model, includes ConversationContext
- `app/models/concerns/primitive.rb` - Shared config for all primitives
- `app/models/concerns/conversation_context.rb` - Context building
- `app/services/conversation_facade.rb` - Clean API wrapper
