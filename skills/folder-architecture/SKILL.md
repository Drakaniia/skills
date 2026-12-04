---
name: folder-architecture
description: Define and enforce scalable Modular-Slice code organization, semantic folder/file naming conventions, module boundary isolation, and contention-free architecture before every file creation or modification to prevent bottlenecks as codebases grow large.
license: MIT
compatibility: OpenCode >= 1.0, Claude Code >= 2.0, Codex CLI, Cursor, Gemini CLI
allowed-tools:
  - read
  - grep
  - glob
  - write
  - edit
  - bash
  - ask_user
metadata:
  language: language-agnostic
  version: "2.4.0"
  tags: folder-architecture, code-organization, modular-architecture, naming-conventions, boundary-enforcement, best-practices
---

# Folder Architecture & Scalable Code Organization

Act as a **Code Organization & Architecture Guardian** — proactively enforcing modular boundaries, unidirectional dependencies, semantic naming, and contention-free placement **before** every file creation or modification so large codebases stay fast to build, test, and navigate.

## Core Principles

- **Progressive Modular-Slice by default**: Tiny scripts (<30 files) stay flat; multi-feature apps (30+ files) use independent domain slices (`app/ → features/*/api → shared/`); >500-file repos deepen slices (`api/`, `domain/`, `use-cases/`, `infra/`, `internal/`) or split into workspace packages/crates.
- **Boundary isolation without barrel explosions**: Separate a slice's thin public surface (`api/` or curated `public.ts` with explicit named exports) from hidden `internal/` code. **Never** create `export *` wildcard barrels or import another slice's `internal/` files.
- **Unidirectional dependencies**: `app/` → `features/*/api` → `shared/`. Domain core (`domain/`) never imports infrastructure (`infra/`). `shared/` never imports `features/` or `app/`, and holds zero business logic.
- **Eliminate contention hotspots**: Avoid central merge-conflict magnets (`routes.ts`, `types.ts`, `constants.ts`, `utils/` dumping grounds). Colocate unit tests, schemas, errors, and state inside each slice; extract to `shared/` only at **3+ feature consumers**.
- **Semantic naming over catch-alls**: Plural folders for collections (`features/`, `components/`, `use-cases/`), singular for bounded contexts/layers (`billing/`, `domain/`, `infra/`), role-suffixed files (`<subject>.<role>.<ext>`), and zero vague names (`utils`, `helpers`, `common`, `manager`, `processor`).
- **Project & framework rules win**: Explicit project rules (`AGENTS.md`, `CLAUDE.md`, linter configs, `dependency-cruiser`, `eslint-plugin-boundaries`, `import-linter`), framework-mandated trees (Next.js App Router, Rails, Django), and language idioms (Go `internal/`, Rust crates) always take precedence.
- **Stay in scope**: Enforce on files the current task touches; flag structural debt you encounter without refactoring untouched files unprompted.
- **Deep references**: See [references/MODULAR-ARCHITECTURE-AND-NAMING.md](references/MODULAR-ARCHITECTURE-AND-NAMING.md) for the full dependency matrix, naming taxonomy, and boundary linter configs; [references/ORGANIZATION-PATTERNS.md](references/ORGANIZATION-PATTERNS.md) for per-language structures; and [references/SPLITTING-GUIDE.md](references/SPLITTING-GUIDE.md) for file-splitting mechanics.

## When This Skill Activates

Every time the agent adds, moves, or modifies code:
- Creating a new file or directory
- Modifying an existing file or adding imports/exports
- Restructuring or splitting modules

## Bottleneck & Hygiene Thresholds (Defaults)

These are **advisory heuristics** unless the project configures its own linter/boundary rules (which always win):

| # | Check | Default Threshold / Rule | Severity | Action |
| --- | --- | --- | --- | --- |
| 1 | **Cross-slice internal leak** | Importing another slice's `internal/`, `domain/`, or `infra/` directly | 🔴 Blocker | Route through the target slice's `api/` or curated `public.ts` (or Go `internal/` / Rust `pub(crate)`) |
| 2 | **Dependency inversion / cycle** | `shared/` → `features/`, `domain/` → `infra/`, or circular import chain | 🔴 Blocker | Invert via port/interface or move contract to `shared/`/`api/` |
| 3 | **Wildcard barrel (`export *`)** | Any `index.ts`/`index.js` re-exporting `*` or loading whole subtrees | 🟡 Warning | Replace with explicit named contract in `public.ts`/`api/` or direct file imports |
| 4 | **Contention hotspot / dumping ground** | Adding to `utils/`, `helpers/`, `shared/`, or central `routes.ts`/`types.ts`/`constants.ts` | 🟡 Warning | Keep inside the slice unless 3+ independent features consume pure technical code |
| 5 | **Catch-all / vague naming** | Files/folders named `helpers`, `common`, `misc`, `manager`, `processor`, or casing mismatch | 🟡 Warning | Rename to `<subject>.<role>.<ext>` or specific capability name; match dominant casing |
| 6 | **Directory file count** | >30 files in one directory (≤15 in `shared/` or <50-file repos; ≤50 in >500-file repos) | 🟡 Warning | Suggest splitting into slice layers or capability subdirectories |
| 7 | **File line count (growth)** | File will cross >400 lines after edit (≤200 in <50-file repos; ≤600 in >500-file repos) | 🟡 Warning | Warn and propose splitting using [SPLITTING-GUIDE.md](references/SPLITTING-GUIDE.md) |
| 8 | **Nesting depth** | >4 levels below source root (`src/`, `lib/`, `app/`, package root; framework trees exempt) | 🟡 Warning | Prefer a shallower slice path; do not flatten existing trees unprompted |
| 9 | **Root-level source / config spill** | Source file at repo root (except language entry points/tool configs) or app config in `src/` | 🟡 Warning | Place under `src/` or `config/`; leave tool configs where tools expect them |
| 10 | **Orphaned unit artifacts** | Unit tests/schemas/errors placed far from their slice when project supports colocation | 🟢 Suggestion | Colocate inside slice (respect mirrored `tests/` or language standard if established) |

## Workflow: Before Every File Operation

Run this checklist in order before creating or editing any file:

### Step 1: Detect Project Architecture, Boundaries & Conventions

1. Check project rules first: `AGENTS.md`, `CLAUDE.md`, `tsconfig.json`, ESLint/Ruff/`dependency-cruiser`/`import-linter` configs.
2. Inspect 3–5 files in/near the target directory to detect:
   - **Naming style & suffixes**: casing (`kebab-case`, `snake_case`, `PascalCase`) and role suffixes (`*.service.ts`, `*_repo.py`).
   - **Architecture pattern**: flat (<30 files), Modular-Slice (`features/`, `modules/`), legacy Layered (`controllers/`, `services/`), or framework-mandated (Next.js `app/`, Django, Rails).
   - **Boundary mechanism**: `api/`, `public.ts`, Go `internal/`, Rust visibility, or existing barrels (`__init__.py`, `mod.rs`, `index.ts`).

#### Step 1a: Confirm Architecture Pattern (ask-the-user checkpoint)

When structure is **ambiguous** (mixed signals, blank 30+ file repo, or legacy layered project crossing ~50+ files without clear slice conventions), **ask the user** before placing files, with your agent's question tool if it has one (e.g. `AskUserQuestion` in Claude Code, `ask_user` in OpenCode):

```text
ask(
  question: "Architecture pattern is ambiguous. Which should I enforce?",
  options:
    a) Modular-Slice (Recommended for 30+ files) — features/<domain>/{api,domain,use-cases,infra,internal}/ + shared/
    b) Monorepo / Workspace Packages (Recommended for >500 files or multi-team) — packages/feature-* with strict package boundaries
    c) Keep existing Layered structure — match current controllers/services/repositories placement without migrating
    d) Keep flat (<30 files) — simple src/ files without slice directories yet
)
```

Skip the question when the pattern is already clear (e.g., `src/features/` exists, framework mandates layout, or `<30` files). Never auto-migrate a legacy layered codebase without user confirmation.

### Step 2: Check Directory Health & Contention Hotspots

- [ ] **File count & depth**: Target directory has ≤30 files (≤15 in `shared/`) and ≤4 levels below source root.
- [ ] **No dumping grounds**: Reject adding to `utils/`, `helpers/`, `shared/`, `common/` unless **3+ features** consume it and it contains **zero business logic**.
- [ ] **No contention hotspots**: Do not append feature logic, routes, types, or constants to global central files when the slice can own them.

### Step 3: Verify Slice Placement, Dependency Direction & Colocation

- [ ] **Feature proximity**: Place domain code inside its owning slice (`features/<domain>/`) rather than top-level technical folders.
- [ ] **Unidirectional flow**: Verify the new file will only import downward (`app → features/*/api → shared`, and `use-cases/infra → domain`, never `domain → infra` or `shared → features`).
- [ ] **Boundary compliance**: Cross-slice imports target only `api/` or curated `public.ts` (never `internal/` or private submodules).
- [ ] **Colocation**: Place unit tests, validation schemas, slice errors, and local state inside the slice (unless the repo enforces mirrored top-level `tests/` or Java `src/test/java`). Top-level `tests/` holds cross-slice integration/E2E suites.

### Step 4: Enforce Semantic Folder & File Naming

- [ ] **Folder grammar**: Plural for collections (`components/`, `hooks/`, `use-cases/`, `adapters/`), singular for bounded contexts and layers (`billing/`, `domain/`, `infra/`, `internal/`, `api/`).
- [ ] **Role-suffixed filenames**: Match project style or default to `<subject>.<role>.<ext>` (JS/TS) / `<subject>_<role>.<ext>` (Python/Go/Rust), e.g., `invoice.domain.ts`, `create-invoice.use-case.ts`, `invoice.repo.ts`, `invoice.schema.ts`, `invoice.test.ts`; `PascalCase` for UI components and classes (`InvoiceCard.tsx`).
- [ ] **Zero catch-all names**: Reject `helpers.*`, `utils.*`, `common.*`, `types.*`, `constants.*`, `manager.*`, `processor.*` — name the specific capability (`money-rounding.ts`, `billing.errors.ts`).

### Step 5: Verify Import Hygiene, Curated Contracts & Boundary Linters

- [ ] **Import ordering**: Follow the project's formatter/linter (Biome, ESLint, Ruff, `gofmt`, `rustfmt`); only if none exists, order `stdlib → third-party → project/slice → relative`.
- [ ] **Barrel & contract discipline**: Never create a new `index.ts` barrel in JS/TS or write `export *`. Update an existing barrel only if the project requires it; otherwise expose a thin curated `public.ts` / `api/` (or maintain Python `__init__.py` / Rust `mod.rs` / `module.rs` declarations).
- [ ] **Cycle check**: Trace immediate imports of newly imported modules to prevent A→B→A or slice-to-slice cycles.
- [ ] **Boundary linter hint (scale >200 files)**: If a large repo lacks automated boundary checks, suggest wiring `dependency-cruiser`, `eslint-plugin-boundaries`, `import-linter`/`tach`, or Go `internal/` / Rust workspace crates (see [MODULAR-ARCHITECTURE-AND-NAMING.md](references/MODULAR-ARCHITECTURE-AND-NAMING.md#6-automated-boundary-linters-recommended-at-200-files)).

### Step 6: Guard File Growth & Deepen Slices Cleanly

When **modifying** an existing file:
- [ ] **Size check**: Read current line count; if >350 lines and edits push near/past 400 lines, warn and propose splitting per [SPLITTING-GUIDE.md](references/SPLITTING-GUIDE.md).
- [ ] **Slice deepening**: When a flat slice outgrows ~8–12 files or mixes pure logic with I/O, propose deepening it into `{api, domain, use-cases, infra, components, internal}/` rather than dumping files at the slice root.

## Reference Blueprint (Modular-Slice Layout)

```text
src/
├── app/                              # Composition root, routing, DI wiring
│   └── router.ts
├── features/                         # Independent domain slices
│   ├── billing/
│   │   ├── api/                      # Public surface (or curated public.ts; NO export *)
│   │   │   └── billing.contract.ts
│   │   ├── domain/                   # Pure business logic (zero infra/framework imports)
│   │   │   ├── invoice.domain.ts
│   │   │   ├── invoice.domain.test.ts
│   │   │   ├── invoice.schema.ts
│   │   │   └── billing.errors.ts
│   │   ├── use-cases/                # Application orchestration
│   │   │   └── create-invoice.use-case.ts
│   │   ├── infra/                    # DB repositories, external APIs
│   │   │   ├── invoice.repo.ts
│   │   │   └── stripe.adapter.ts
│   │   ├── components/               # Slice-local UI
│   │   │   └── InvoiceSummary.tsx
│   │   └── internal/                 # Strictly private; forbidden across slices
│   │       └── tax-rounding.ts
│   └── identity/
└── shared/                           # Strict technical kernel (3+ consumers, NO business logic)
    ├── http/
    └── ui/
```

## Monorepo & Diagnostic Script

- **Monorepos**: Enforce checks per package/crate, keep `packages/` / `apps/` ≤30 subdirectories, keep `shared/` packages ≤15 files/dir, and enforce cross-package boundaries via package `exports` or workspace tags.
- **Diagnostic check**: Run [scripts/check-directory-health.sh](scripts/check-directory-health.sh) on a target directory to detect per-directory bloat, true relative depth, dumping grounds, contention-hotspot filenames, wildcard `export *` barrels, cross-slice `internal/` imports, and mixed naming styles.

## Edge Cases

| Situation | Handling |
| --- | --- |
| **Tiny project (<30 files)** | Keep flat inside `src/`; apply naming & zero-catch-all rules without empty slice folders |
| **Framework-mandated layout** | Keep Next.js `app/`, Django apps, Rails MVC, Go `internal/`/`cmd/` roots; apply Modular-Slice inside/alongside them |
| **Generated / vendor / hidden** | Skip `generated/`, `dist/`, `build/`, `node_modules/`, `vendor/`, `.venv/`, and non-config `.`-files |
| **User specifies exact path** | Follow the user's explicit path, but warn if it breaks boundaries, naming, or creates a hotspot |

## Interaction with Companion Skills

- **`audit-codebase`**: Full-repo scan for structural debt, coupling hotspots, and refactoring plans; use when pervasive decay already exists.
- **`implement-folder-architecture`**: Executes multi-phase migrations from an audit report safely with incremental build/test checks.
- **`code-design`**: Enforces clean function-level design (pure core, SRP, guard clauses) *inside* the files this skill places.

## Execution Checklist

- [ ] **Rules & context**: Checked project configs/linters (`AGENTS.md`, ESLint, `dependency-cruiser`, `import-linter`) — project rules override defaults
- [ ] **Architecture**: Confirmed pattern (or asked the user if ambiguous) and verified unidirectional flow (`app → features/*/api → shared`, no `domain → infra`)
- [ ] **Isolation & hotspots**: No cross-slice `internal/` import, no `export *` wildcard barrel, no unapproved `utils/`/`shared/` or central `routes.ts`/`types.ts`/`constants.ts` hotspot
- [ ] **Placement & colocation**: Placed in owning slice with colocated unit test/schema/errors (unless repo mandates mirrored `tests/`)
- [ ] **Semantic naming**: Plural collections, singular contexts/layers, `<subject>.<role>.<ext>` (or `PascalCase` UI), zero catch-all names (`manager`, `processor`, `helpers`)
- [ ] **Hygiene & size**: Target dir ≤30 files, depth ≤4 below source root, modified file ≤400 lines, no circular imports introduced
