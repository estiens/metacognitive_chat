#!/usr/bin/env python3
"""
Review Diff Helper Script

Usage: python review_diff.py [--security] [--performance]

Gets git diff and formats a code review request.
"""

import subprocess
import sys
import json


def get_git_diff() -> tuple[str, list[str]]:
    """Get the current git diff and list of changed files."""
    # Get diff
    diff = subprocess.run(
        ["git", "diff", "--cached"],
        capture_output=True,
        text=True
    )
    if not diff.stdout:
        diff = subprocess.run(
            ["git", "diff"],
            capture_output=True,
            text=True
        )

    # Get changed files
    files = subprocess.run(
        ["git", "diff", "--name-only"],
        capture_output=True,
        text=True
    )

    return diff.stdout, files.stdout.strip().split("\n")


def format_review_request(
    files: list[str],
    review_type: str = "full",
    focus: str | None = None
) -> dict:
    """Format a code review request."""
    request = {
        "step": f"Reviewing changes: {', '.join(files[:3])}{'...' if len(files) > 3 else ''}",
        "step_number": 1,
        "total_steps": 2,
        "next_step_required": True,
        "findings": "Beginning review of staged/unstaged changes",
        "review_type": review_type,
        "review_validation_type": "external",
        "relevant_files": [f"/path/to/repo/{f}" for f in files if f],
        "confidence": "exploring"
    }

    if focus:
        request["focus_on"] = focus

    return request


def main():
    review_type = "full"
    focus = None

    if "--security" in sys.argv:
        review_type = "security"
        focus = "vulnerabilities, auth, input validation"
    elif "--performance" in sys.argv:
        review_type = "performance"
        focus = "bottlenecks, efficiency, resource usage"

    diff_content, files = get_git_diff()

    if not files or files == [""]:
        print("No changes detected. Stage or modify files first.")
        sys.exit(1)

    print(f"Found {len(files)} changed files:")
    for f in files[:10]:
        print(f"  - {f}")
    if len(files) > 10:
        print(f"  ... and {len(files) - 10} more")
    print()

    request = format_review_request(files, review_type, focus)

    print("Review Request:")
    print(json.dumps(request, indent=2))


if __name__ == "__main__":
    main()
