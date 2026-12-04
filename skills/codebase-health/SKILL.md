---
name: codebase-health
description: Use when starting any session, or when unsure which codebase-health skill applies. Routes to audit-codebase, folder-architecture, code-design, and implement-folder-architecture. Establishes that codebase health is continuous practice, not a one-time audit.
metadata:
  version: "2.4.0"
---

# Codebase Health

Codebase health is continuous practice, not a one-time audit. Pick the skill that
matches what you are about to do:

| Skill | When it fires |
| --- | --- |
| `audit-codebase` | User says the codebase feels cluttered, disorganized, or hard to navigate |
| `implement-folder-architecture` | An audit report exists and the fixes need executing |
| `folder-architecture` | About to create, move, or modify any file (boundaries, naming, placement) |
| `code-design` | Reviewing, writing, or refactoring a function |

The loop: **audit → fix → prevent.** Audit finds the problems,
`implement-folder-architecture` fixes them, and `folder-architecture` plus
`code-design` keep them from coming back.

## Standing rule: 400-line files

Check a file's line count **before** editing it (or the project's own limit,
e.g. ESLint `max-lines`).

- **>350 lines** and the edit pushes it past 400 → warn and propose a split.
- **>400 lines** → make the requested change, flag the size, propose a split.

Never split as a drive-by — route to `folder-architecture` + `code-design`.
All thresholds are advisory; project rules (linters, `AGENTS.md`) win.
