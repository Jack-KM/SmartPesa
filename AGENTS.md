# AGENTS.md

Project instructions for AI coding assistants working in this repository.

## User preferences

- **Do not modify code the user has not explicitly instructed you to change.**
  - When asked to "upload/save to GitHub", commit and push the user's existing
    work as-is. Do NOT use that as an opportunity to refactor, tweak, or
    "improve" files.
  - Never revert, rewrite, or overwrite the user's uncommitted working-tree
    changes (e.g. by pulling a committed/older version from git) unless the
    user explicitly asks for a revert.
  - If a task seems to require changing code the user didn't request, stop and
    ask for clarification instead of editing.
- Prefer asking a short clarifying question over making an unrequested code
  change when intent is ambiguous.
