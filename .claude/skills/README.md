# Claude Agent Skills

Custom skills for Claude Code that wrap MCP (Model Context Protocol) servers, following the official Claude Skills specification.

## Structure

Each skill is a directory with:
- `SKILL.md` - Main instructions with YAML frontmatter (required)
- `scripts/` - Helper scripts (optional)
- Additional `.md` files - Extended documentation (optional)

```
.claude/skills/
├── README.md                    # This file
│
├── exa-search/                  # Web search via Exa AI
│   └── SKILL.md
│
├── pal-chat/                    # Collaborative thinking
│   ├── SKILL.md
│   └── scripts/
│
├── pal-debug/                   # Root cause analysis
│   ├── SKILL.md
│   └── scripts/quick_debug.py
│
├── pal-analyze/                 # Code analysis
│   └── SKILL.md
│
├── pal-codereview/              # Code review
│   ├── SKILL.md
│   └── scripts/review_diff.py
│
├── pal-consensus/               # Multi-model debate
│   ├── SKILL.md
│   └── scripts/debate.py
│
├── pal-planner/                 # Task planning
│   └── SKILL.md
│
├── pal-secaudit/                # Security audit
│   └── SKILL.md
│
├── pal-testgen/                 # Test generation
│   └── SKILL.md
│
├── pal-refactor/                # Refactoring analysis
│   └── SKILL.md
│
├── pal-thinkdeep/               # Deep investigation
│   └── SKILL.md
│
└── ide-diagnostics/             # VS Code integration
    └── SKILL.md
```

## Available Skills

### Search
| Skill | MCP Tool | Purpose |
|-------|----------|---------|
| `exa-search` | `mcp__exa__web_search` | Real-time web search |

### PAL Development Tools
| Skill | MCP Tool | Purpose |
|-------|----------|---------|
| `pal-chat` | `mcp__pal__chat` | Brainstorming, discussion |
| `pal-debug` | `mcp__pal__debug` | Root cause analysis |
| `pal-analyze` | `mcp__pal__analyze` | Code analysis |
| `pal-codereview` | `mcp__pal__codereview` | Systematic code review |
| `pal-consensus` | `mcp__pal__consensus` | Multi-model debate |
| `pal-planner` | `mcp__pal__planner` | Task planning |
| `pal-secaudit` | `mcp__pal__secaudit` | Security audit |
| `pal-testgen` | `mcp__pal__testgen` | Test generation |
| `pal-refactor` | `mcp__pal__refactor` | Refactoring analysis |
| `pal-thinkdeep` | `mcp__pal__thinkdeep` | Deep investigation |

### IDE Integration
| Skill | MCP Tool | Purpose |
|-------|----------|---------|
| `ide-diagnostics` | `mcp__ide__getDiagnostics` | VS Code diagnostics |
| | `mcp__ide__executeCode` | Jupyter execution |

## How Skills Work

### Progressive Loading

1. **Metadata** (always loaded, ~100 tokens)
   - `name` and `description` from YAML frontmatter
   - Claude knows skill exists and when to trigger it

2. **Instructions** (loaded when triggered)
   - Full SKILL.md body with workflows and examples
   - Loaded via bash when relevant to request

3. **Scripts** (loaded as needed)
   - Python scripts executed via bash
   - Output returned without loading script into context

### SKILL.md Format

```yaml
---
name: skill-name
description: Brief description and trigger conditions.
---

# Skill Title

## When to Use
[Conditions that trigger this skill]

## Quick Start
[Minimal example to get started]

## Parameters
[Full parameter documentation]

## Examples
[Detailed usage examples]
```

## Usage with MCP Tools

These skills document how to use the underlying MCP tools. Example:

```python
# Using pal-debug skill
result = mcp__pal__debug(
    step="Investigating: API timeout errors",
    step_number=1,
    total_steps=3,
    next_step_required=True,
    findings="Initial investigation",
    confidence="exploring",
    relevant_files=["/app/api/routes.py"]
)
```

## PAL Server Info

- **Version**: 9.8.2
- **Default Model**: openai/gpt-5
- **Available Models**: 21 via OpenRouter

Top models (all score 100):
- `openai/gpt-5` - Strong reasoning
- `deepseek/deepseek-v3.2` - Thinking-enabled, 262K context
- `google/gemini-3-flash-preview` - 1M context
- `x-ai/grok-4.1` - 2M context

## Creating New Skills

1. Create directory: `.claude/skills/my-skill/`
2. Create `SKILL.md` with YAML frontmatter
3. Add helper scripts in `scripts/` if needed
4. Test by asking Claude to use the skill

### Frontmatter Requirements

- `name`: Max 64 chars, lowercase + hyphens only
- `description`: Max 1024 chars, describe purpose AND triggers
