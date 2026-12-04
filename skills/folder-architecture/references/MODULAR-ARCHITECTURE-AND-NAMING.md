# Modular-Slice Architecture, Boundary Rules & Semantic Naming

Deep reference for `folder-architecture`. Explains the concrete code-organization rules that eliminate cross-team merge contention, coupling bottlenecks, and slow incremental builds/tests as a codebase grows.

## 1. Progressive Scaling Ladder

Do not force heavy layering on tiny scripts, and do not switch architectures mid-project from Layered to Feature-First. Scale the **same** Modular-Slice structure smoothly:

| Scale | Shape | Layout | Boundary mechanism |
| --- | --- | --- | --- |
| **Tiny (<30 files)** | Flat | `src/` with capability-named files (`invoice.service.ts`, `invoice.test.ts`) | Direct module imports |
| **Growing (30–200 files)** | Lightweight Slices | `src/app/`, `src/features/<domain>/`, `src/shared/` | Explicit `api/` or curated `public.ts` + `internal/` |
| **Large (200–500+ files)** | Deep Modular-Slices | `features/<domain>/{api,domain,use-cases,infra,components,internal}/` | Automated boundary linter (`dependency-cruiser`, `eslint-plugin-boundaries`, `import-linter`) |
| **Multi-team (>500 files)** | Workspace Packages / Crates | `apps/*`, `packages/feature-*`, `packages/shared-*` | Package `exports` / Go `internal/` / Rust workspace crates / build-graph boundaries |

**Legacy Layered Codebases:** If an existing repo already uses top-level `controllers/`, `services/`, `repositories/`, do not scatter inconsistent slices unprompted. Match existing placement unless the user confirms an incremental strangler migration via `ask_user`.

## 2. Unidirectional Dependency Matrix

Every import must flow **downward** across architectural layers and **only through public surfaces** across slices:

| From \ To | `app/` (composition) | `features/A/api` (`public.ts`) | `features/A/internal` (`domain`/`infra`) | `features/B/api` | `shared/` (kernel) |
| --- | --- | --- | --- | --- | --- |
| **`app/`** | Allowed | Allowed | **Forbidden** | Allowed | Allowed |
| **`features/A/*`** | **Forbidden** | Allowed (self) | Allowed (self only) | Allowed (or via `app/` events) | Allowed |
| **`features/A/domain/`** | **Forbidden** | Self types/contracts only | Self `domain/` only (**no `infra/`**) | **Forbidden** | Pure `shared/` types/helpers only |
| **`shared/`** | **Forbidden** | **Forbidden** | **Forbidden** | **Forbidden** | Allowed (`3+` consumers, zero business logic) |

**Key invariants:**
- **Pure domain core**: `domain/` holds business entities, value objects, and pure rules. Never import database clients, HTTP frameworks, queues, or env readers into `domain/`. Put those in `infra/` and wire via ports/interfaces.
- **No upward imports**: `shared/` never imports `features/` or `app/`; `features/` never imports `app/`.
- **No cross-slice internal reach-in**: `features/orders` must **never** import `features/billing/internal/...`, `features/billing/infra/...`, or `features/billing/domain/...` directly. Import only from `features/billing/api/...` or `features/billing/public.ts`.

## 3. Public Contract vs. Internal Isolation (Zero Wildcard Barrels)

Large codebases degrade when every directory has an `index.ts` full of `export * from './...'` — a single import forces bundlers, test runners, and typecheckers to evaluate the entire subgraph and creates hidden circular dependencies.

**Rule:** Separate **public surface** from **internal implementation** without wildcard re-exports:

| Language / Ecosystem | Public Surface | Internal Isolation | Rule |
| --- | --- | --- | --- |
| **JS / TS** | `features/<slice>/api/` files or a single curated `public.ts` with explicit named exports (`export { createInvoice } from './use-cases/create-invoice.use-case'`) | `features/<slice>/internal/` (and unexported `domain/`, `infra/`) | **Never** write `export *`. Inside the same slice, import sibling files directly rather than going through `public.ts`. |
| **Python** | `features/<slice>/api.py` or curated `__init__.py` with explicit `__all__` | `features/<slice>/_internal/` or private `_module.py` | Enforce cross-slice rules with `import-linter` or `tach`. |
| **Go** | Exported identifiers in `internal/<domain>/` package root | `internal/<domain>/internal/` (compiler-enforced!) | Use Go's built-in `internal/` directory compiler rule to make illegal imports fail `go build`. |
| **Rust** | `pub` items re-exported from `<domain>.rs` (or crate `lib.rs`) | Private `mod`s or `pub(crate)` / `pub(super)` | Prefer separate workspace crates (`crates/billing`) when compile times or team ownership grow. |
| **Java / C#** | `public` classes in `<domain>.api` package / `Public` types | Package-private classes (Java) / `internal` classes in separate `.csproj` (C#) | Enforce with `ArchUnit` (Java) or `NetArchTest` (C#). |

## 4. Contention-Hotspot Elimination & Slice Colocation

Merge conflicts and slow reviews cluster around central "everybody touches this" files. Decentralize them into each slice:

| Contention Hotspot (Avoid) | Slice-Owned Replacement |
| --- | --- |
| Central `src/routes.ts` listing 100+ routes | `features/<slice>/routes.ts` composed once in `app/router.ts` |
| Giant `src/types.ts` or `src/models.ts` | `features/<slice>/domain/<subject>.schema.ts` (exported via `api/` only if cross-slice) |
| Central `src/constants.ts` or `src/errors.ts` | `features/<slice>/domain/<subject>.errors.ts` and slice-local config |
| Central `src/store/` Redux/Zustand mega-slice | `features/<slice>/state/<subject>.store.ts` |
| `src/utils/` or `src/helpers/` catch-all | Keep inside `features/<slice>/internal/`; promote to `shared/` **only** when **3+ independent features** need it and it contains **zero business logic** |
| Detached `tests/` mirroring every unit file (unless repo standard) | Colocate unit tests (`invoice.domain.test.ts`), schemas, errors, and state inside the slice; reserve top-level `tests/` for cross-slice integration & E2E suites |

## 5. Semantic Folder & File Naming Convention

A developer or agent should know **what a file does, which domain owns it, and what architectural layer it sits in** from the path alone — without opening the file.

### Folder Naming Rules
- **Plural for collections**: `features/`, `components/`, `hooks/`, `use-cases/`, `adapters/`, `workers/`, `schemas/`
- **Singular for bounded contexts and architectural layers**: `billing/`, `identity/`, `domain/`, `infra/`, `internal/`, `api/`, `shared/`, `app/`
- **Lowercase kebab-case** for multi-word folders in JS/TS/web (`order-fulfillment/`, `use-cases/`), **snake_case** in Python/Rust/Go (`order_fulfillment/`), **PascalCase** in C# (`OrderFulfillment/`). Match the project's dominant convention when established.

### File Naming Convention: `<subject>.<role>.<ext>` (or `<subject>_<role>.<ext>`)

| Role | JS / TS Example | Python / Go / Rust Example | Responsibility |
| --- | --- | --- | --- |
| **Domain rules** | `invoice.domain.ts` | `invoice_domain.py` / `invoice.go` | Pure entities, invariants, calculations (no I/O) |
| **Use case / App service** | `create-invoice.use-case.ts` | `create_invoice_use_case.py` | Orchestrates domain + ports for one user action |
| **Service (lightweight slice)** | `invoice.service.ts` | `invoice_service.py` | Combined slice orchestration before splitting use-cases |
| **Repository / Adapter** | `invoice.repo.ts`, `stripe.adapter.ts` | `invoice_repo.py`, `stripe_adapter.rs` | DB queries, HTTP clients, queue publishers (`infra/`) |
| **Controller / Route handler** | `invoice.handler.ts`, `invoice.route.ts` | `invoice_handler.go` | Transport parsing, validation, HTTP/RPC response |
| **Schema / Contract / DTO** | `invoice.schema.ts` | `invoice_schema.py` | Validation schemas and public boundary types |
| **State / Store** | `invoice.store.ts` | — | Slice-local client state or cache |
| **Errors** | `invoice.errors.ts` | `invoice_errors.py` | Domain/slice-specific error classes or codes |
| **UI Component** | `InvoiceSummary.tsx` | — | `PascalCase` for React/Vue/Svelte component files |
| **Tests** | `invoice.domain.test.ts` | `test_invoice_domain.py` / `invoice_test.go` | Colocated unit/contract tests |

### Banned Catch-All Names (Reject & Rename)
Never name files or folders after generic containers that hide intent:
- **Files**: `utils.*`, `helpers.*`, `common.*`, `misc.*`, `types.*`, `constants.*`, `manager.*`, `processor.*`, `data.*`, `stuff.*`
- **Replace with capability/role names**: `money-rounding.ts`, `billing-errors.ts`, `retry-backoff.ts`, `invoice-status.schema.ts`, `payment-gateway.adapter.ts`

## 6. Automated Boundary Linters (Recommended at >200 Files)

AI pre-edit checks prevent drift during authoring, but mechanical enforcement in CI guarantees zero regressions across large teams:

| Stack | Recommended Tool | Minimal Boundary Rule |
| --- | --- | --- |
| **TypeScript / JS** | `eslint-plugin-boundaries`, `dependency-cruiser`, or `sheriff` | Deny `features/*` → `features/*/internal/**`, deny `shared/**` → `features/**`, deny `**/domain/**` → `**/infra/**`, forbid `export *` via ESLint `no-restricted-syntax` |
| **Monorepos (JS/TS)** | Nx `@nx/enforce-module-boundaries` or Turborepo package `exports` | Restrict `scope:*` tags and `type:app` / `type:feature` / `type:shared` layers |
| **Python** | `import-linter` or `tach` | Define `independence` contracts across `features.*` and `layers` contract (`app` → `features` → `shared`) |
| **Go** | Native `internal/` + `go vet` / `depguard` | Place slice implementation in `internal/<slice>/internal/`; block disallowed cross-imports in `.golangci.yml` `depguard` |
| **Rust** | Cargo workspace crates + `pub(crate)` | Split large slices into `crates/<slice>/`; Cargo forbids cyclic crate dependencies by design |
| **Java / C#** | `ArchUnit` / `NetArchTest` | Assert `domain` package/namespace does not depend on `infra` or `presentation` in unit tests |

### Minimal `dependency-cruiser` Starter (`.dependency-cruiser.cjs`)
```javascript
module.exports = {
  forbidden: [
    { name: "no-circular", severity: "error", from: {}, to: { circular: true } },
    {
      name: "no-shared-to-features",
      severity: "error",
      from: { path: "^src/shared/" },
      to: { path: "^src/(features|app)/" },
    },
    {
      name: "no-cross-slice-internals",
      severity: "error",
      from: { path: "^src/features/([^/]+)/" },
      to: {
        path: "^src/features/(?!$1/)[^/]+/(internal|domain|infra|use-cases)/",
      },
    },
    {
      name: "no-domain-to-infra",
      severity: "error",
      from: { path: "/domain/" },
      to: { path: "/(infra|adapters|components|app)/" },
    },
  ],
};
```
