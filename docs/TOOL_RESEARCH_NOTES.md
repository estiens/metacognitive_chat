# OpenRouter Enhanced - Tool Calling Research Notes

## API Comparison: Chat Completions vs Responses API

| Aspect | `complete()` | `responses()` |
|--------|--------------|---------------|
| Endpoint | `/chat/completions` | `/responses` |
| Input | `messages` array | `input` string or array |
| Output | `choices[].message` | `output[]` typed items |
| Reasoning | Not supported | `reasoning` parameter ✅ |
| Tool calling | Supported ✅ | Supported ✅ |
| Token limit | `max_tokens` | `max_output_tokens` |
| **Streaming** | **Supported ✅** | **Not yet supported ❌** |

### Key Insight
**Streaming is only available with Chat Completions API (`complete()`), NOT with Responses API (`responses()`).**

The gem's Responses API docs explicitly state:
> "Future Enhancements: The following features are planned but not yet implemented: Streaming support"

## Recommendation for MetaCognitive Chat

### For Actor (user-facing chat) - Use Chat Completions
```ruby
# Streaming for real-time UX
client.stream_complete(messages, model: actor.model_id) do |chunk|
  broadcast(chunk.content)
end
```

### For Director (background analysis) - Either API works
```ruby
# Option 1: Chat Completions with tools (streaming optional)
response = client.complete(
  messages,
  model: director.model_id,
  tools: director_tools,
  tool_choice: "auto"
)

# Option 2: Responses API with reasoning (no streaming, but has reasoning)
response = client.responses(
  analysis_prompt,
  model: "openai/o4-mini",
  tools: director_tools,
  reasoning: { effort: "medium" }  # Built-in reasoning!
)
```

### Responses API Benefits for Director
- **Built-in reasoning** with effort levels (minimal/low/medium/high)
- Simpler input format (string instead of messages array)
- Access to reasoning steps via `response.reasoning_summary`
- Good for analysis tasks where streaming isn't needed

## Tool Calling Support

Both APIs support tool calling with the same tool definitions:
- `tool_choice: "auto"` - model decides
- `tool_choice: "required"` - force tool use
- `tool_choice: "none"` - prevent tool use

Tool execution helper:
```ruby
results = response.execute_tool_calls do |name, arguments|
  case name
  when "adjust_system_prompt"
    handle_prompt_adjustment(arguments)
  when "compress_context"
    handle_compression(arguments)
  end
end
```

## Parallel Tool Calls

OpenRouter supports parallel tool execution - the model can return multiple tool calls in one response, and they can be executed concurrently.
