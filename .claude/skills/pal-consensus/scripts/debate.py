#!/usr/bin/env python3
"""
Multi-Model Debate Helper Script

Usage: python debate.py "<proposal>"

Sets up a pro/con debate between models.
"""

import sys
import json


# Available high-quality models for debate
MODELS = {
    "gpt5": "openai/gpt-5",
    "deepseek": "deepseek/deepseek-v3.2",
    "gemini": "google/gemini-3-flash-preview",
    "grok": "x-ai/grok-4.1",
    "seed": "bytedance-seed/seed-1.6"
}


def format_consensus_request(proposal: str, models: list[dict]) -> dict:
    """Format a consensus request for multi-model debate."""
    return {
        "step": f"Evaluate: {proposal}",
        "step_number": 1,
        "total_steps": len(models) + 2,  # analysis + each model + synthesis
        "next_step_required": True,
        "findings": "Beginning independent analysis before consulting models",
        "models": models
    }


def main():
    if len(sys.argv) < 2:
        print("Usage: python debate.py \"<proposal>\"")
        print()
        print("Example:")
        print('  python debate.py "Should we use GraphQL instead of REST?"')
        print()
        print("Available models for debate:")
        for key, model in MODELS.items():
            print(f"  {key}: {model}")
        sys.exit(1)

    proposal = sys.argv[1]

    # Default: GPT-5 for, DeepSeek against
    models = [
        {"model": MODELS["gpt5"], "stance": "for"},
        {"model": MODELS["deepseek"], "stance": "against"}
    ]

    request = format_consensus_request(proposal, models)

    print("Consensus Request:")
    print(json.dumps(request, indent=2))
    print()
    print("Models participating:")
    for m in models:
        print(f"  - {m['model']} ({m['stance']})")


if __name__ == "__main__":
    main()
