#!/usr/bin/env python3
"""
Quick Debug Helper Script

Usage: python quick_debug.py <issue_description> <file1> [file2] ...

Initiates a debug investigation with PAL MCP.
"""

import sys
import json


def format_debug_request(issue: str, files: list[str]) -> dict:
    """Format a debug request for the PAL MCP debug tool."""
    return {
        "step": f"Investigating: {issue}",
        "step_number": 1,
        "total_steps": 3,
        "next_step_required": True,
        "findings": "Initial investigation - gathering context",
        "hypothesis": "Unknown - needs investigation",
        "confidence": "exploring",
        "relevant_files": files
    }


def main():
    if len(sys.argv) < 3:
        print("Usage: python quick_debug.py <issue_description> <file1> [file2] ...")
        print()
        print("Example:")
        print('  python quick_debug.py "API returns 500 on POST" /app/api/routes.py')
        sys.exit(1)

    issue = sys.argv[1]
    files = sys.argv[2:]

    request = format_debug_request(issue, files)

    print("Debug Request:")
    print(json.dumps(request, indent=2))
    print()
    print("Copy the above and pass to mcp__pal__debug()")


if __name__ == "__main__":
    main()
