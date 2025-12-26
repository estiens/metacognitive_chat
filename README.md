# MetaCognitive Chat

A Rails API for LLM conversations with meta-cognitive scaffolding. Built on [open_router_enhanced](https://github.com/ESTIENS/open_router_enhanced).

## Quick Start

```ruby
convo = Conversation.create!(user: user, title: "New Chat")

# Basic chat
convo.chat("Hello!")

# Parallel responses (user sees both)
convo.chat("Explain quantum computing", parallel: :qualitative_quantitative)

# Synthesized response (user sees one merged response)
convo.chat("Should we use microservices?", synthesize: :pro_con)

# Retry with different sampling
convo.retry_last(sampling: { temperature: 0.9 })

# Edit a previous message
convo.edit_message(message_id, "corrected content", regenerate: true)

# Check usage
convo.usage_summary
```

## Core Flow

```
Turns 1-4: Normal chat
  User → Actor → Response (Actor builds context)

Turn 5: Director runs async
  User → Actor → Response
                ↓
         Director sees full context
         Director outputs: compressed_history + steering_notes
                ↓
         Context snapshot saved

Turn 6+: Actor gets fresh context
  [Compressed preamble] + [Last 5 messages] + [New message]
  Old context is gone
```

## Primitives

| Primitive | Purpose | Blocking |
|-----------|---------|----------|
| **Actor** | User-facing chat | Yes |
| **Director** | Context compression + steering (every N turns) | Yes |
| **Adjunct** | Observer (fire-and-forget) or Injector (modifies context) | Configurable |
| **ToolCoordinator** | Execute tools on Actor's behalf | Yes |
| **CircuitBreaker** | Safety, human-in-loop | Yes (when tripped) |
| **ErrorHandler** | Retry, fallback, graceful degradation | Depends |
| **ChatOpsLoop** | Privileged ops (model switching, settings) | No |
| **MemoryManager** | Storage + retrieval backends | No |
| **ParallelConversation** | Multi-model responses (user sees all) | Yes |
| **MultiPerspectiveSynthesizer** | Behind-scenes synthesis | Yes |
| **MessageOperations** | Retry + Edit | Yes |

## Services

```
app/services/
├── actor_service.rb              # Main chat
├── director_service.rb           # Context compression
├── adjunct_service.rb            # Observer/injector execution
├── tool_coordinator_service.rb   # Tool execution for Actor
├── circuit_breaker_service.rb    # Safety checks
├── error_handler_service.rb      # Error strategies
├── chat_ops_loop.rb              # Privileged ops
├── memory_manager.rb             # Storage/retrieval
├── parallel_conversation_service.rb
├── multi_perspective_synthesizer.rb
├── message_operations.rb         # Retry/edit
├── conversation_facade.rb        # Clean API wrapper
├── primitive_service.rb          # Base class
├── concerns/
│   └── usage_tracker.rb          # Token/cost tracking
└── v2/tools/                     # Future: Director tool handlers
```

## Key Features

### Parallel vs Synthesis

```ruby
# Parallel: User sees both responses side-by-side
convo.chat("Compare options", parallel: :qualitative_quantitative)

# Synthesis: User sees one merged response
convo.chat("Pros and cons?", synthesize: :pro_con)
```

Presets: `:qualitative_quantitative`, `:creative_analytical`, `:pro_con`, `:expert_panel`, `:optimist_pessimist`

### Retry vs Edit

```ruby
# Retry: Same context, new generation
convo.retry_last(sampling: { temperature: 0.9 })

# Edit: Modify previous message, keep subsequent messages
convo.edit_message(msg_id, "corrected text")

# Edit + regenerate from that point
convo.edit_message(msg_id, "corrected text", regenerate: true)
```

### Adjuncts

```ruby
# Observers (fire-and-forget)
convo.add_adjunct(:archivist, interval: 10)  # Extract facts/entities
convo.add_adjunct(:analyst, interval: 10)    # Track sentiment
convo.add_adjunct(:tagger, interval: 20)     # Generate tags

# Injectors (modify context)
Adjunct.create_injector(
  conversation: convo,
  name: "Fact Checker",
  prompt: "Verify claims and inject corrections..."
)
```

### Usage Tracking

```ruby
convo.usage_summary
# => { total_tokens: 15000, total_cost: 0.02, by_model: [...], by_operation: [...] }
```

## Configuration

```ruby
conversation.update_settings!(
  "director_interval" => 5,           # Run every N turns (0 = disabled)
  "recent_messages_count" => 5,       # Keep last N after compression
  "actor_model" => "anthropic/claude-3.5-sonnet",
  "director_model" => "anthropic/claude-3-haiku",
  "sampling" => { "temperature" => 0.7, "min_p" => 0.1 }
)
```

## Setup

```bash
bundle install
rails db:migrate

# Environment
export OPENROUTER_API_KEY=your_key
export REDIS_URL=redis://localhost:6379

# Run
rails server

# Background jobs
bundle exec sidekiq
```

## Frontend

Hotwire frontend included:
- `GET /` - Conversation list
- `GET /conversations/:id` - Chat view with streaming
- ActionCable for real-time updates
- Turbo Frames for Turbo Native compatibility

## API

```bash
POST /api/v1/conversations/:id/messages    # Send message
POST /api/v1/conversations/:id/retry       # Retry last
PATCH /api/v1/messages/:id                 # Edit message
GET /api/v1/conversations/:id/status       # Status
GET /api/v1/conversations/:id/usage        # Usage stats
```
