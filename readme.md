# Codebase Health

[![npm](https://img.shields.io/npm/v/@qwenzy/codebase-health?label=npm)](https://www.npmjs.com/package/@qwenzy/codebase-health)
[![license](https://img.shields.io/npm/l/@qwenzy/codebase-health)](./LICENSE)

> Language-agnostic agent skills for keeping codebases healthy — one audits structure, another executes fixes, a third prevents decay, a fourth ensures the code _inside_ files is well-designed, and a fifth routes between them.

Agent skills are reusable instructions that coding agents (Claude Code, Codex, OpenCode, and others) discover and load on demand. This repo is packaged as a plugin built around a single philosophy: **codebase health is a continuous practice, not a one-time audit.**

## Quick Install

### Any agent — `npx skills`

```bash
# Install all five skills into every supported agent, no prompts
npx skills add Drakaniia/skills --all

# Install all five skills (prompts for which agents)
npx skills add Drakaniia/skills

# Install into specific agents only
npx skills add Drakaniia/skills --skill '*' -a claude-code -a codex -a cursor

# Install specific skills
npx skills add Drakaniia/skills --skill folder-architecture
npx skills add Drakaniia/skills --skill audit-codebase

# Install globally instead of project-local
npx skills add Drakaniia/skills -g

# See what's available without installing
npx skills add Drakaniia/skills --list
```

This uses the [skills CLI](https://github.com/vercel-labs/skills) by Vercel Labs, which installs agent skills into OpenCode, Claude Code, Codex, Cursor, and many other agents. Requires [Node.js](https://nodejs.org) for `npx`.

The skills CLI copies each skill directory whole (`SKILL.md`, `references/`, `scripts/`) into `.agents/skills/` and links it into each agent's own skills folder (`.claude/skills/` for Claude Code). It does not register the session-start hook; the `codebase-health` router skill loads on demand instead. Use a plugin install below to get the hook. The bundled `scripts/*.sh` need `bash` (Git Bash on Windows); every skill also works without them.

### Claude Code

```text
/plugin marketplace add Drakaniia/skills
/plugin install codebase-health@codebase-health
```

### Codex

```bash
codex plugin marketplace add Drakaniia/skills
codex plugin add codebase-health@codebase-health
```

### OpenCode

OpenCode uses its own plugin install; install codebase-health separately even
if you already use it in another harness.

Tell OpenCode:

```text
Fetch and follow instructions from https://raw.githubusercontent.com/Drakaniia/skills/refs/heads/main/.opencode/INSTALL.md
```

Detailed docs: [docs/README.opencode.md](./docs/README.opencode.md)

<details>
<summary>Manual setup (opencode.json / opencode.jsonc)</summary>

V1 (`plugin`, singular):

```json
{
  "plugin": ["@qwenzy/codebase-health@latest"]
}
```

V2 — 2.0.4 or later (`plugins`, plural):

```json
{
  "plugins": ["@qwenzy/codebase-health@latest"]
}
```

OpenCode installs and caches npm plugins with Bun at startup, so there is no
`npm install` step — and adding the package to a `package.json` is _not_
enough, the `plugin`/`plugins` entry is what loads it. Pin an exact version
(`@qwenzy/codebase-health@2.1.1`) if you would rather not track `latest`.

</details>

OpenCode has no `SessionStart` hook, so the package ships a small OpenCode
adapter at `.opencode/plugins/codebase-health.js` (its `main`). It registers
the bundled `skills/` directory, registers the `/codebase-health` command, and
injects the router via `experimental.chat.system.transform` — the same opt-out
rules apply.

`/codebase-health` is a reference card: it lists every skill with its own
description and the condition it fires under, and does nothing else. It runs no
audit and changes no files.

Working inside a clone of this repo needs no config at all: OpenCode
auto-discovers `.opencode/plugins/*.js`, so the adapter loads on its own.
Elsewhere, add the published package to `plugin` (V1) or `plugins` (V2) as above.

Prefer npm? The package is public, so `npm view @qwenzy/codebase-health` and
`npm pack @qwenzy/codebase-health@latest` both work for inspection — installing
it that way still does not register the plugin without the `plugin` entry.

Every install path above installs the same five skills. The session-start hook is registered for Claude Code and Codex, which read the shared `hooks/hooks.json`.

> **Moving from `npx skills` to a plugin?** Install the plugin as above and remove the skill directories the skills CLI created, so the agent does not load each skill twice.

## The Five Skills

| Skill                                                                        | What It Does                                                                                                                                                                                                                                                                        | When It Activates                                                                                |
| ---------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| **[audit-codebase](./skills/audit-codebase/)**                               | Scans any repo (language-agnostic) and flags structural issues: folder bloat, oversized files (>400 lines), deep nesting (>4 levels), naming inconsistencies, orphaned files, doc sprawl, and empty directories. Generates a structured markdown report with before/after diagrams. | On demand — when a codebase feels cluttered, disorganized, or hard to navigate.                  |
| **[implement-folder-architecture](./skills/implement-folder-architecture/)** | Executes the structural fixes from an audit report — moves files, splits directories, updates imports, barrel files, and verifies builds incrementally after each phase.                                                                                                            | After `audit-codebase` generates a report, or when a systematic folder reorganization is needed. |
| **[folder-architecture](./skills/folder-architecture/)**                     | Enforces scalable Modular-Slice code organization, semantic folder/file naming (`<subject>.<role>.<ext>`), module boundary isolation (`api/` vs `internal/`, zero `export *` barrels), and contention-hotspot elimination _before_ every file creation or modification. | Every time the agent adds or edits code — proactive prevention. |
| **[code-design](./skills/code-design/)**                                     | Enforces clean function-level design inside files — pure functions, single responsibility, guard clauses, imperative shell pattern, side-effect management, and top-to-bottom readability. Includes a 5-step review checklist and 7 red flags.                                      | During code review, function creation, or when refactoring oversized functions.                  |
| **[codebase-health](./skills/codebase-health/)**                             | A thin router. It does not do any work itself — it maps the current situation to the right skill above, and is what the session-start hook injects so the routing table is already in context.                                                                                      | At session start, and whenever it is unclear which of the four skills applies.                   |

> **Language support:** All skills are language-agnostic — they work on Python, JavaScript/TypeScript, Go, Rust, Java, C#, Ruby, PHP, and any other language. Each includes language-specific reference guides for organization patterns, file-splitting mechanics, and function-level design traps.

## How It Works

Most codebases decay slowly. A file here, a directory there. Before long, you have 47 files in `src/utils/`, a 900-line `services.py`, and no clear convention for where anything goes.

The four working skills approach the problem from opposite ends:

1. **audit-codebase** scans any codebase and surfaces _all_ the structural issues — bloated directories, oversized files, deep nesting, naming chaos, orphaned files. It produces a report with ASCII trees and Mermaid diagrams.

2. **implement-folder-architecture** executes the structural fixes from the audit report — moving files, splitting directories, updating imports, and verifying builds incrementally.

3. **folder-architecture** runs _before_ every file operation — creating, modifying, or moving files. It enforces Modular-Slice boundaries (`app → features/*/api → shared`), semantic naming, slice colocation, and zero wildcard barrels or contention hotspots so large codebases stay fast and decoupled.

4. **code-design** enforces clean function-level design _inside_ files — pure functions, single responsibility, guard clauses, side-effect management, and top-to-bottom readability. It runs during code review and function creation.

One is a health checkup. Another is the contractor that does the renovation. The third is the daily hygiene that keeps things clean. The fourth ensures the code inside is as clean as the structure around it. Together they form a layered defense: audit to find problems, fix them systematically, prevent them from recurring, and write clean code from the start.

The fifth, **codebase-health**, is the router that sits on top of that loop and points at whichever step you are on.

## Session-Start Bootstrap

Installing the plugin registers a `SessionStart` hook (`hooks/session-start.mjs`, zero npm dependencies). On startup, resume, clear, and after a compaction, it reads `skills/codebase-health/SKILL.md` and injects it as session context. It needs **Node.js >= 18** on the host.

The effect: the routing table is already in the model's context before you say anything, so the right skill tends to get picked without a round trip. The hook reads the router at runtime rather than embedding a copy, so editing `SKILL.md` is the only place the routing text lives.

The hook never fails loudly. Any error — missing file, malformed config — still exits `0`, because a non-zero hook exit can wedge a session in the host.

### Opting Out

Either of these disables the bootstrap:

```bash
# Environment variable: 0, off, false, no (case-insensitive)
export CODEBASE_HEALTH=off
```

```json
// ~/.config/codebase-health/config.json
{ "bootstrap": false }
```

The skills themselves stay installed either way; you just lose the automatic injection. A malformed config file fails open — it does not disable the hook.

## How They Work Together

- **Already messy?** Run `audit-codebase` → get a full report → run `implement-folder-architecture` to execute the fix → `folder-architecture` keeps it clean → `code-design` ensures functions inside are well-designed.
- **Starting fresh?** `folder-architecture` activates during file ops, `code-design` activates during function creation — both prevent structural and functional decay from the start.
- **Not sure which one applies?** Ask for `codebase-health` and let the router decide.

## Invoking Skills

Claude Code namespaces plugin skills, so the installed commands are:

| Command                                          | Description                                                      |
| ------------------------------------------------ | ---------------------------------------------------------------- |
| `/codebase-health`                               | Route to the right skill for the current task                    |
| `/codebase-health:audit-codebase`                | Scan codebase for structural health issues and generate a report |
| `/codebase-health:implement-folder-architecture` | Execute folder architecture migration from an audit report       |
| `/codebase-health:folder-architecture`           | Enforce clean folder organization before file operations         |
| `/codebase-health:code-design`                   | Review and enforce clean function-level design inside files      |

Codex exposes the router as `$codebase-health`. OpenCode has no namespaced
skill commands, so the plugin registers a single `/codebase-health` command
whose body is the routing table itself — the same text the bootstrap injects.
Other hosts use their own skill-invocation syntax; the skill directories are
plain `SKILL.md` files either way.

### Manual Install

Plugin manifests ship for Claude Code, Codex, and OpenCode. For anything else, skills are auto-discovered from their directory — clone this repo or copy the skill directories to the appropriate location for your platform:

| Platform    | Location                                            |
| ----------- | --------------------------------------------------- |
| Claude Code | `.claude/skills/` or `~/.claude/skills/`            |
| Codex CLI   | `.codex/skills/` or `~/.codex/skills/`              |
| Cursor      | `.cursor/rules/` (see platform docs)                |
| Gemini CLI  | `.agents/skills/` or `~/.agents/skills/`            |
| OpenCode    | `.opencode/skills/` or `~/.config/opencode/skills/` |

For per-agent permissions, configure in `opencode.json`:

```json
{
  "permission": {
    "skill": {
      "audit-codebase": "allow",
      "code-design": "allow",
      "folder-architecture": "allow",
      "implement-folder-architecture": "allow"
    }
  }
}
```

Each skill follows the [Agent Skills open standard](https://openagentskills.dev) — one `SKILL.md` per directory, YAML frontmatter with `name` and `description`, progressive disclosure loading.

## Contributing and Releasing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the development setup and
[RELEASING.md](RELEASING.md) for the release workflow.

## License

MIT
