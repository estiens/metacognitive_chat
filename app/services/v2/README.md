# V2 Services

These are more advanced services for future iterations.

## tools/

Tool handlers for Director/ToolCoordinator when using tool-calling mode.

In MVP, Director just outputs text (compressed context + steering).
These handlers are for when you want Director to use actual tools:

- `adjust_system_prompt_handler.rb` - Modify Actor's system prompt
- `give_note_handler.rb` - Send guidance to Actor
- `inject_context_handler.rb` - Add context to conversation
- `compress_context_handler.rb` - Summarize older messages
- `request_revision_handler.rb` - Ask Actor to revise response
- `evaluate_response_handler.rb` - Quality check responses
- `analyze_trajectory_handler.rb` - Check conversation direction

## Usage (Future)

```ruby
# Enable tool-based Director
conversation.update_settings!(
  "director_mode" => "tools",
  "director_tools" => ["adjust_system_prompt", "give_note", "compress_context"]
)

# Director will then use OpenRouter tool calling to decide which tools to use
```
