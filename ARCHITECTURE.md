# Meta-Cognitive Chat System Architecture

## Overview

A Rails application that provides a meta-cognitive layer around LLM conversations, enabling:
- Dynamic system prompt adjustment based on conversation analysis
- Context management (compression, highlighting, summarization)
- Multi-LLM synthesis (query multiple models, synthesize responses)
- Configurable meta-loops that run at specified intervals

## Core Concepts

### Meta-Loops
Meta-loops are background processes that analyze and modify conversations:

1. **Steering Loop** - Adjusts system prompts to keep conversations on track
2. **Context Manager Loop** - Compresses/summarizes context to manage token limits
3. **Multi-Perspective Loop** - Queries multiple LLMs and synthesizes viewpoints
4. **Quality Assurance Loop** - Evaluates response quality and suggests improvements

### Data Model

```
┌─────────────────────────────────────────────────────────────────┐
│                           User                                   │
├─────────────────────────────────────────────────────────────────┤
│ id, email, name, preferences (jsonb), created_at, updated_at    │
└─────────────────────────────────────────────────────────────────┘
                                │
                                │ has_many
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                       Conversation                               │
├─────────────────────────────────────────────────────────────────┤
│ id, user_id, title, system_prompt, active_system_prompt,        │
│ meta_config (jsonb), status, token_count, created_at, updated_at│
└─────────────────────────────────────────────────────────────────┘
                                │
                    ┌───────────┼───────────┐
                    │           │           │
                    ▼           ▼           ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────────────────┐
│   Message    │  │  MetaLoop    │  │  ContextSnapshot         │
├──────────────┤  ├──────────────┤  ├──────────────────────────┤
│ id           │  │ id           │  │ id                       │
│ conversation │  │ conversation │  │ conversation_id          │
│ role         │  │ loop_type    │  │ compressed_context       │
│ content      │  │ config       │  │ key_points (jsonb)       │
│ metadata     │  │ interval     │  │ token_count              │
│ compressed   │  │ last_run_at  │  │ created_at               │
│ highlighted  │  │ enabled      │  └──────────────────────────┘
│ token_count  │  │ created_at   │
│ created_at   │  └──────────────┘
└──────────────┘
        │
        │ has_many
        ▼
┌─────────────────────────────────────────────────────────────────┐
│                      MetaAnalysis                                │
├─────────────────────────────────────────────────────────────────┤
│ id, message_id, meta_loop_id, analysis_type, result (jsonb),    │
│ suggested_action, applied, created_at                           │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                      LlmConfig                                   │
├─────────────────────────────────────────────────────────────────┤
│ id, name, model_id, provider, capabilities (jsonb),             │
│ cost_per_token, max_tokens, default_params (jsonb),             │
│ created_at, updated_at                                          │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│                    MultiPerspectiveQuery                         │
├─────────────────────────────────────────────────────────────────┤
│ id, conversation_id, original_message_id, query_text,           │
│ synthesis (text), status, created_at                            │
└─────────────────────────────────────────────────────────────────┘
                                │
                                │ has_many
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                    PerspectiveResponse                           │
├─────────────────────────────────────────────────────────────────┤
│ id, multi_perspective_query_id, llm_config_id, response_text,   │
│ metadata (jsonb), created_at                                    │
└─────────────────────────────────────────────────────────────────┘
```

## Meta-Loop Types

### 1. SteeringLoop
Analyzes conversation trajectory and adjusts system prompts.

```ruby
{
  type: "steering",
  interval: 5,  # Run every 5 messages
  config: {
    goals: ["stay focused", "maintain helpful tone"],
    constraints: ["avoid off-topic tangents"],
    adjustment_model: "anthropic/claude-3-haiku"
  }
}
```

### 2. ContextManagerLoop
Compresses and highlights important context.

```ruby
{
  type: "context_manager",
  interval: 10,  # Run every 10 messages
  config: {
    max_context_tokens: 8000,
    compression_model: "openai/gpt-4o-mini",
    highlight_key_facts: true,
    summarization_strategy: "progressive"
  }
}
```

### 3. MultiPerspectiveLoop
Queries multiple LLMs for diverse viewpoints.

```ruby
{
  type: "multi_perspective",
  trigger: "on_demand",  # Or interval-based
  config: {
    models: [
      "anthropic/claude-3.5-sonnet",
      "openai/gpt-4o",
      "google/gemini-pro"
    ],
    synthesis_model: "anthropic/claude-3.5-sonnet",
    synthesis_prompt: "Synthesize these perspectives..."
  }
}
```

### 4. QualityLoop
Evaluates and improves response quality.

```ruby
{
  type: "quality",
  interval: 3,
  config: {
    evaluator_model: "openai/gpt-4o-mini",
    criteria: ["accuracy", "helpfulness", "clarity"],
    auto_improve: false
  }
}
```

## API Endpoints

### Conversations
- `POST /api/v1/conversations` - Create conversation with meta-config
- `GET /api/v1/conversations/:id` - Get conversation with messages
- `PATCH /api/v1/conversations/:id` - Update meta-config
- `DELETE /api/v1/conversations/:id` - Delete conversation

### Messages
- `POST /api/v1/conversations/:id/messages` - Send message (triggers meta-loops)
- `GET /api/v1/conversations/:id/messages` - List messages
- `GET /api/v1/messages/:id/analysis` - Get meta-analysis for message

### Meta-Loops
- `GET /api/v1/conversations/:id/meta_loops` - List meta-loops
- `POST /api/v1/conversations/:id/meta_loops` - Add meta-loop
- `PATCH /api/v1/meta_loops/:id` - Update meta-loop config
- `POST /api/v1/meta_loops/:id/trigger` - Manually trigger loop

### Multi-Perspective
- `POST /api/v1/conversations/:id/multi_perspective` - Query multiple LLMs
- `GET /api/v1/multi_perspective_queries/:id` - Get query results

### Context
- `GET /api/v1/conversations/:id/context` - Get current context state
- `POST /api/v1/conversations/:id/compress` - Force context compression
- `GET /api/v1/conversations/:id/snapshots` - List context snapshots

## Service Objects

### LlmOrchestrator
Central service for managing LLM interactions.

```ruby
class LlmOrchestrator
  def chat(conversation, message, options = {})
  def analyze(content, analysis_type, model: nil)
  def multi_query(query, models:)
  def synthesize(responses, prompt:)
end
```

### MetaLoopRunner
Executes meta-loops based on configuration.

```ruby
class MetaLoopRunner
  def run(conversation)
  def run_steering(conversation)
  def run_context_manager(conversation)
  def run_multi_perspective(conversation, query)
  def run_quality(conversation, message)
end
```

### ContextManager
Handles context compression and management.

```ruby
class ContextManager
  def compress(conversation)
  def highlight(messages)
  def summarize(messages)
  def estimate_tokens(content)
  def create_snapshot(conversation)
end
```

## Background Jobs

- `MetaLoopJob` - Runs meta-loops asynchronously
- `ContextCompressionJob` - Compresses context in background
- `MultiPerspectiveJob` - Queries multiple LLMs in parallel
- `UsageTrackingJob` - Tracks token usage and costs

## Configuration

```ruby
# config/initializers/open_router.rb
OpenRouter.configure do |config|
  config.access_token = ENV["OPENROUTER_API_KEY"]
  config.site_name = "MetaCognitive Chat"
  config.site_url = ENV["APP_URL"]
  config.auto_heal_responses = true
  config.healer_model = "openai/gpt-4o-mini"
end
```

## Primitive System (v2)

All meta-cognitive components inherit from the `Primitive` concern providing:

- **Blocking behavior**: Does this primitive gate conversation flow?
- **Priority levels**: critical, high, default, low (Sidekiq queues)
- **Timeout handling**: Max execution time before fallback
- **Sampling params**: temperature, top_p, min_p, max_tokens per type

### Primitives

| Primitive | Blocking | Priority | Timeout | Purpose |
|-----------|----------|----------|---------|---------|
| Actor | Yes | critical | 60s | User-facing chat |
| Director | Yes | high | 30s | Context compression |
| Adjunct | Varies | low | 45s | Observers/Injectors |
| ToolCoordinator | Yes | high | 30s | Tool execution |
| CircuitBreaker | Yes | critical | 5s | Safety guard |

### Adjunct System

Adjuncts are LLM observers/injectors for meta-cognitive processing:

**Observers** (non-blocking, fire-and-forget):
- `archivist`: Extract facts, entities, action items
- `analyst`: Track sentiment, topic coherence
- `tagger`: Generate tags/categories
- `summarizer`: Create running summaries
- `extractor`: Pull structured data

**Injectors** (blocking, modify context):
- `memory_retriever`: Inject relevant memories
- `fact_checker`: Verify claims, inject corrections

### Agent System

For multi-agent scenarios:

```ruby
Agent
├── role: director/actor/critic/synthesizer/custom
├── model_id
├── system prompts (base and active)
├── config (jsonb)
├── available_tools
└── has_many: tool_runs, prompt_versions, interactions
```

### Conversation Flow

```
User → [CircuitBreaker] → Actor → [ToolCoordinator?] → Response
                                         │
                          [turn % N == 0?] → Director (async)
                                         │
                                    → Adjuncts (fire-and-forget)
```

## Tech Stack (v2)

- **Ruby**: 4.0.0-preview3
- **Rails**: 8.1
- **LLM**: OpenRouter (via open_router_enhanced gem)
- **Jobs**: Sidekiq + Redis
- **Database**: PostgreSQL with JSONB
- **Testing**: RSpec, FactoryBot, Faker

## Enum Syntax (Rails 8)

```ruby
# Required syntax
enum :status, { pending: 0, completed: 1 }
```

## Future Considerations

- WebSocket support for real-time streaming
- React Native / PWA frontend
- Plugin system for custom meta-loops
- Conversation branching and forking
- Export/import conversation with meta-data
