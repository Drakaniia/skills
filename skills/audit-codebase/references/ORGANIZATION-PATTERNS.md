## Core Concepts — Glossary & Enforcement

These core principles address both file hygiene and large-codebase engineering bottlenecks (coupling, merge contention, and build/test blast radius):

| Concept | Definition | Enforced By | Threshold / Check |
| --- | --- | --- | --- |
| **Separation of Concerns (SoC)** | Splitting a program so domain logic, presentation, and infrastructure live in distinct areas. At folder level: `domain/`, `use-cases/`, `infra/`, `ui/`. At function level: pure core vs imperative shell (I/O at edges). | `folder-architecture` + `code-design` | `>400 lines` = mixed concerns; `shared/` must hold zero business logic; `domain/` must not import `infra/` |
| **Single Responsibility Principle (SRP)** | A file, class, or module should have one reason to change. At file level: one clear domain subject and architectural role (`invoice.service.ts`). | `code-design` (function-level), `audit-codebase` + `folder-architecture` (file-level) | Function `>30 lines` or `>2 indent`; file `>400 lines` → split; reject catch-all names (`manager`, `processor`, `utils`) |
| **Modular-Slice Architecture** | Organizing code into independent domain slices (`features/<domain>/`) under a unidirectional hierarchy: `app/` → `features/*/api` → `shared/`. Replaces flat layered trees as soon as multiple domains exist. | `folder-architecture`, `audit-codebase`, `implement-folder-architecture` | Progressive scaling: `<30` files flat; `30+` files lightweight slices; `>500` files deep slices or monorepo packages |
| **Boundary Isolation** | Separating a slice's thin public contract (`api/` or curated `public.ts` with explicit named exports) from hidden `internal/` implementation, with zero `export *` wildcard barrels. | `folder-architecture`, `audit-codebase`, boundary linters | Cross-slice imports into `internal/` forbidden; `export *` wildcard barrels banned; native visibility enforced (Go `internal/`, Rust `pub(crate)`) |
| **Contention-Hotspot Elimination** | Removing central files every PR modifies (`routes.ts`, `types.ts`, `constants.ts`, `utils/` dumping grounds) by colocating unit tests, schemas, errors, and state inside each slice. | `folder-architecture`, `audit-codebase` | `shared/` requires `3+` features and `≤30` files; reject central catch-all registries; prefer slice colocation |
| **Semantic Naming** | Folders use plural for collections (`features/`, `components/`, `use-cases/`) and singular for bounded contexts/layers (`billing/`, `domain/`, `infra/`). Files encode subject + role (`<subject>.<role>.<ext>`). | `folder-architecture`, `audit-codebase` | Match dominant casing + role suffix; ban vague names (`utils`, `helpers`, `common`, `misc`, `types`, `constants`, `manager`) |

> **How they connect:** `SoC` + `SRP` define what belongs together → `Modular-Slice Architecture` + `Boundary Isolation` keep coupling unidirectional and blast radius small → `Contention-Hotspot Elimination` + `Semantic Naming` keep teams moving in parallel without merge conflicts. See [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for file-splitting mechanics.

---

## Universal Principles (Any Language)

These principles apply regardless of stack:

1. **Root is for metadata only** — README.md, LICENSE, CI config, dependency manifests, and tool configs
2. **Unidirectional dependency flow** — `app/` (composition) → `features/*/api` (public contracts) → `shared/` (technical kernel); domain core never imports infrastructure
3. **Boundary isolation over wildcard barrels** — expose explicit named contracts (`api/` or curated `public.ts`, Go `internal/`, Rust `pub(crate)`), never `export *` from internal directories
4. **Slice colocation** — unit tests, schemas, errors, and slice state live with the slice; top-level `tests/` holds cross-slice integration/E2E tests (unless the repo or language mandates mirrored `tests/`)
5. **Eliminate contention hotspots** — avoid central `routes.ts`, `types.ts`, `constants.ts`, and `utils/` dumping grounds; extract to `shared/` only at 3+ independent feature consumers
6. **Semantic naming** — plural collection folders, singular context/layer folders, role-suffixed files (`<subject>.<role>.<ext>`); zero catch-all names (`helpers`, `common`, `manager`, `processor`)

---

## Language-Specific Patterns

### Python (Django/Flask/FastAPI)

**Standard conventions:**

- Snake case for files (`user_profile.py`)
- Django apps: `myapp/models.py`, `myapp/views.py`, `myapp/urls.py`
- Flask/FastAPI: flat or feature-based

**Typical structure:**

```
project/
  ├── myapp/
  │   ├── models.py
  │   ├── views.py
  │   ├── urls.py
  │   └── admin.py
  ├── config/
  │   ├── settings.py
  │   └── urls.py
  └── manage.py
```

**Refactoring tip:** For Django, group related models/views/urls into apps by domain. For Flask/FastAPI, prefer feature-based folders over technical layers.

#### Splitting Mechanics (Python)

- **Module unit:** Any `.py` file is a module. A directory with `__init__.py` is a package.
- **Import mechanism:** `from module import name`, `import package.module`, `from package import module`
- **Visibility:** `_prefix` indicates private (convention). `__all__` in `__init__.py` controls wildcard exports.
- **Folder creation:** When splitting a file into 3+ modules, create a package directory with `__init__.py` that re-exports the public API. For 1-2 extracted modules, keep in same directory.
- **Barrel file:** `__init__.py` serves as the barrel file, re-exporting public symbols from submodules.
- **Common pitfalls:**
  - Forgetting to create or update `__init__.py` breaks imports
  - Relative imports (`from . import sibling`) must be updated when files move
  - `sys.path` manipulation breaks when files are restructured
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### JavaScript / TypeScript (React, Next.js, Node.js)

**Standard conventions:**

- Kebab-case for files and directories (`user-profile.tsx`)
- React components use PascalCase (`UserProfile.tsx`)
- Next.js App Router: file paths ARE routes

**Typical structures:**

_React / TypeScript (Modular-Slice):_

```
src/
  ├── app/                          ← composition root, routing, providers
  ├── features/
  │   ├── billing/
  │   │   ├── api/                  ← explicit public surface (or curated public.ts)
  │   │   ├── domain/               ← pure rules (invoice.domain.ts, invoice.domain.test.ts)
  │   │   ├── use-cases/            ← application orchestration (create-invoice.use-case.ts)
  │   │   ├── infra/                ← external adapters (stripe.adapter.ts, invoice.repo.ts)
  │   │   ├── components/           ← slice-local UI (InvoiceTable.tsx)
  │   │   └── internal/             ← private helpers; forbidden to import across slices
  │   └── users/
  └── shared/                       ← strict technical kernel (3+ consumers, no business logic)
      ├── ui/
      └── http/
```

_Next.js App Router:_

```
app/
  ├── layout.tsx                  ← root layout (required)
  ├── page.tsx                    ← home page
  ├── (marketing)/                ← route group (no URL prefix)
  │   ├── layout.tsx
  │   └── page.tsx
  ├── users/
  │   ├── page.tsx
  │   ├── layout.tsx
  │   └── [id]/
  │       └── page.tsx
  ├── _components/                ← private folder (not routed)
  │   └── UserCard.tsx
  ├── _lib/
  │   └── utils.ts
  └── api/                        ← API routes
      └── users/
          └── route.ts
lib/                              ← shared code (outside app/)
  ├── db.ts
  └── utils.ts
components/
  └── shared/
```

**Next.js routing conventions:**

- **File paths ARE routes** — `app/users/[id]/page.tsx` → `/users/:id`
- **Route groups** `(group)` — organize without affecting URL structure
- **Private folders** `_folder` — prefix with underscore to exclude from routing (for co-located components, utils, etc.)
- Public code lives in `app/` for route co-location; shared code lives outside `app/` at project root

**Refactoring tip:** Avoid dumping all components in one folder. Group by feature/page. Keep `components/` for truly shared UI only. Use route groups to separate marketing, dashboard, and auth sections within `app/`.

#### Splitting Mechanics (JavaScript / TypeScript)

- **Module unit:** Any `.js`/`.ts`/`.tsx`/`.jsx` file with `export`/`import` is an ES Module.
- **Import mechanism:** `import { X } from './module'` (named), `import X from './module'` (default), `export { X }`, `export default X`
- **Visibility:** Only `export`ed symbols are visible outside the module. Everything else is private.
- **Barrel file:** `index.ts` or `index.js` re-exports from sibling modules. Optional in JS/TS — follow the project. In large apps internal barrels often slow builds/tests, defeat tree-shaking and cause circular imports, so many codebases ban them; a library's package entry point is the exception.
- **Folder creation:** When extracting 3+ files, create a subdirectory. Add an `index.ts` barrel only if the project already uses barrels; otherwise consumers import the module files directly. For 1-2 files, keep in same directory.
- **Common pitfalls:**
  - Circular dependencies are common — check for cycles when splitting
  - If the project uses barrels, the `index.ts` barrel must be updated to preserve the public API; if not, update consumers' import paths instead
  - Default exports must be handled carefully when re-exporting
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### Go

**Standard conventions:**

- Snake_case for files (`user_service.go`)
- **No official project layout** — Go has no mandated directory structure. The Go team's advice: keep it simple, put a `go.mod` at root, organize by domain.
- `internal/` enforces package privacy — packages under `internal/` can only be imported by the parent module
- `cmd/` is the conventional location for binary entry points (one subdirectory per binary)

**Typical structure:**

```
project/
  ├── cmd/
  │   └── server/
  │       └── main.go             ← binary entry point
  ├── internal/
  │   ├── user/
  │   │   ├── service.go
  │   │   ├── repository.go
  │   │   └── handler.go
  │   └── billing/
  ├── go.mod
  └── go.sum
```

> **Note on `pkg/`:** Some projects use a top-level `pkg/` directory for code meant to be shared externally, but this is **controversial** — the Go standard library does not use it, and many in the Go community consider it unnecessary. Prefer exporting from the domain package directly or using `internal/` for private code.

**Refactoring tip:** Use `internal/` for private code. Group by domain (`internal/user/`, `internal/billing/`). Keep packages flat — avoid deep nesting inside `internal/`.

#### Splitting Mechanics (Go)

- **Critical rule:** All `.go` files in the **same directory** belong to the **same package**. You cannot split a package across directories.
- **Import mechanism:** Same-package files share all identifiers automatically (no import needed). Cross-package imports use module path from `go.mod`.
- **Visibility:** Capitalized identifiers = exported (public). Lowercase = package-private.
- **Folder creation:** If extracted code needs a new package, create a new subdirectory with a different `package <name>` declaration. For same-package splitting, all files stay in the same directory.
- **Common pitfalls:**
  - Splitting a Go file into a subdirectory creates a NEW package with a DIFFERENT import path
  - All files in a directory must share the same `package` declaration
  - Moving files between packages requires updating all import paths
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### Rust

**Standard conventions:**

- Snake_case for files (`user_service.rs`)
- Modules declared in `lib.rs` or `main.rs`
- Since Rust 2018 edition, the preferred module root file is `module_name.rs`, NOT `mod.rs`
- Tests live alongside source (unit) or in `tests/` (integration)

**Typical structure (2018+ style — preferred):**

```
project/
  ├── src/
  │   ├── main.rs                  ← declares child modules with `mod user;`
  │   ├── lib.rs                   ← (if library crate)
  │   ├── user.rs                  ← root of the `user` module
  │   ├── user/
  │   │   ├── service.rs           ← submodule of user
  │   │   ├── model.rs
  │   │   └── tests.rs             ← unit tests for user module
  │   ├── billing.rs               ← root of the `billing` module
  │   └── billing/
  │       └── service.rs
  └── tests/
      └── integration_test.rs
```

**Alternative (pre-2018 `mod.rs` style — still valid):**

```
project/
  ├── src/
  │   ├── main.rs
  │   ├── user/
  │   │   ├── mod.rs               ← module root, same role as user.rs above
  │   │   ├── service.rs
  │   │   └── model.rs
  │   └── billing/
  │       ├── mod.rs
  │       └── service.rs
  └── tests/
```

Both styles work. The compiler looks for `module.rs` first, then `module/mod.rs`. Having **both** in the same project causes error E0761. Prefer the 2018+ style for new projects.

**Refactoring tip:** Each domain module gets its own directory. Keep module root files thin — split logic into submodules by concern.

#### Splitting Mechanics (Rust)

- **Module unit:** A file (`module.rs`) or directory (`module/mod.rs` or `module.rs` + `module/`).
- **Module declaration:** `mod module_name;` in the parent file declares a child module.
- **Import mechanism:** `use crate::module::Item;`, `use crate::module::submodule::Item;`
- **Visibility:** `pub` = public, `pub(crate)` = crate-wide, `pub(super)` = parent module only. Default = private.
- **Folder creation:** When splitting a large module into submodules, convert it to a directory:
  - 2018+ style: `module.rs` → keep `module.rs` (root) + create `module/submodule.rs`
  - Legacy style: `module.rs` → `module/mod.rs` + create `module/submodule.rs`
  - The new file must be declared with `pub mod submodule;` in the root file.
- **Common pitfalls:**
  - Forgetting `pub` on re-exports in the module root file makes symbols inaccessible
  - Module paths change: `super::Item` may need updating when depth changes
  - Must declare each new file with `pub mod file_name;` in the module root
  - Having both `module.rs` AND `module/mod.rs` is a compile error (E0761) — pick one style
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### Java / Spring Boot

**Standard conventions:**

- PascalCase for classes (`UserService.java`), camelCase for packages (`com.company.project`)
- Maven/Gradle convention: `src/main/java/`, `src/test/java/`
- Spring Boot officially recommends **feature-based** (domain-first) packages over layered

**Typical structures:**

_Feature-based (recommended by Spring Boot):_

```
src/
  └── main/
      └── java/
          └── com/
              └── company/
                  ├── user/
                  │   ├── UserController.java
                  │   ├── UserService.java
                  │   ├── UserRepository.java
                  │   └── User.java
                  └── billing/
                      └── ...
```

_Layered (traditional — acceptable for simple apps):_

```
src/
  └── main/
      └── java/
          └── com/
              └── company/
                  ├── controller/
                  ├── service/
                  ├── repository/
                  ├── entity/
                  └── config/
```

**Refactoring tip:** Spring Boot's official docs show feature-based packages (`com.example.myapplication.customer.CustomerController`). The `src/main/java/com/company/` prefix alone is 4 nesting levels — combine domain-first with the package prefix but keep total under 5-6 levels. Use layered only for trivial apps.

#### Splitting Mechanics (Java)

- **Module unit:** One top-level public class per file. Filename must match the class name.
- **Package:** Directory structure mirrors the package hierarchy (`com/company/project/` → `package com.company.project`).
- **Import mechanism:** `import com.company.project.UserService;`
- **Visibility:** `public` (everywhere), package-private (no modifier, within package), `private` (class only).
- **Folder creation:** Extracted helper classes go in the same package (same directory). For domain splitting, create a new subdirectory with a new package.
- **Common pitfalls:**
  - Filename must EXACTLY match the public class name (case-sensitive)
  - Only one top-level public class per file
  - Package-private classes are invisible outside the package
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### Ruby on Rails

**Standard conventions:**

- Snake_case for files (`user.rb`)
- Highly opinionated: MVC by default
- `app/models/`, `app/controllers/`, `app/views/`, `app/helpers/`

**Typical structure:**

```
project/
  ├── app/
  │   ├── models/
  │   ├── controllers/
  │   ├── views/
  │   ├── helpers/
  │   └── services/     (custom, for business logic)
  ├── config/
  ├── db/
  │   └── migrate/
  ├── spec/
  │   ├── models/
  │   └── controllers/
  └── Gemfile
```

**Refactoring tip:** For large Rails apps, extract business logic into `app/services/` by domain. Use Rails Engines for truly separate modules.

#### Splitting Mechanics (Ruby)

- **Autoloading:** Rails 6+ uses Zeitwerk — file path MUST match the constant name. `app/models/user.rb` → `User`. `app/services/order_processor.rb` → `OrderProcessor`.
- **Import mechanism:** Rails autoloads by convention. No explicit `require` needed in most cases. `require_relative` for non-Rails code.
- **Folder creation:** Extract concerns to `app/models/concerns/` or `app/controllers/concerns/`. Extract service objects to `app/services/` by domain.
- **Common pitfalls:**
  - File path must exactly match class/module hierarchy for Zeitwerk
  - Concerns must use `ActiveSupport::Concern` for proper module inclusion
  - `require_relative` paths break when files are moved
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### C# / .NET

**Standard conventions:**

- PascalCase for files and classes (`UserService.cs`)
- Namespace mirrors folder structure (`Company.Project.Users`)
- Classic: Controllers, Services, Repositories

**Typical structure:**

```
Project/
  ├── Controllers/
  │   └── UsersController.cs
  ├── Services/
  │   └── UserService.cs
  ├── Repositories/
  │   └── UserRepository.cs
  ├── Models/
  │   └── User.cs
  └── Program.cs
```

**Refactoring tip:** For complex apps, use feature folders: `Features/Users/` containing its own Controller, Service, and Model. Use `internal/` for implementation details not meant to be public.

#### Splitting Mechanics (C#)

- **Module unit:** A `.cs` file containing a class. Filename uses PascalCase (`UserService.cs`).
- **Namespace:** Logical grouping that typically mirrors folder structure (`Company.Project.Users`).
- **Partial classes:** C# allows splitting a single class across multiple files with the `partial` keyword. All partial files must declare `partial class`.
- **Import mechanism:** `using Company.Project.Users;`
- **Visibility:** `public` (everywhere), `internal` (assembly-wide), `private` (class only).
- **Folder creation:** For feature-based organization, create subdirectories like `Features/Users/`. For large solutions, extract into separate `.csproj` projects.
- **Common pitfalls:**
  - All `partial` class files must be in the same assembly
  - Namespace should match folder structure (convention)
  - `internal` members are visible within the same `.csproj` only
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

### PHP / Laravel

**Standard conventions:**

- PascalCase for classes (`UserController.php`)
- Snake_case for files and views
- Highly opinionated MVC structure

**Typical structure:**

```
project/
  ├── app/
  │   ├── Http/
  │   │   ├── Controllers/
  │   │   └── Middleware/
  │   ├── Models/
  │   └── Services/
  ├── config/
  ├── database/
  │   └── migrations/
  ├── resources/
  │   └── views/
  ├── routes/
  └── tests/
```

**Refactoring tip:** For large Laravel apps, group related controllers, models, and services into Modules (`app/Modules/Users/`). Use Service classes to keep controllers thin.

#### Splitting Mechanics (PHP)

- **PSR-4 autoloading:** Namespace maps directly to directory structure. `App\Services\OrderService` → `app/Services/OrderService.php`.
- **Module unit:** One class per file, required by PSR-4. Filename must match class name (case-sensitive).
- **Import mechanism:** `use App\Services\OrderService;`
- **Folder creation:** Extract service classes to `app/Services/`. For modular Laravel, use `app/Modules/` with subdirectories by domain.
- **Common pitfalls:**
  - Run `composer dump-autoload` after moving/renaming files
  - Namespace must exactly match the directory path
  - Laravel facades and helpers don't need `use` statements
- **See also:** [SPLITTING-GUIDE.md](SPLITTING-GUIDE.md) for full before/after code examples

---

## Common Structural Smells (All Languages)

| Smell                        | What it looks like                                                                    | Fix                                                                        |
| ---------------------------- | ------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| **Big dumping ground**       | `utils/`, `helpers/`, `common/`, or `shared/` with unrelated files                    | Keep feature-local; move to `shared/` only with 3+ feature consumers       |
| **Cross-slice internal leak** | `features/orders` importing `features/billing/internal/*` or private repo files      | Route through `billing/api/` or curated `public.ts`; enforce with linter   |
| **Wildcard barrel explosion** | `index.ts` files with `export * from './...'` slowing builds/tests and causing cycles | Replace with direct imports or curated named exports (`public.ts` / `api/`) |
| **Contention hotspots**      | Central `routes.ts`, `types.ts`, `constants.ts` edited by every feature PR            | Decentralize schemas, errors, state, and route registration into slices    |
| **Shotgun surgery**          | Changing one feature requires editing 5+ technical folders (`controllers/`, `models/`) | Consolidate into a Modular-Slice under `features/<domain>/`                |
| **Catch-all naming**         | Files named `helpers.ts`, `manager.py`, `processor.go`, `types.ts`                    | Use `<subject>.<role>.<ext>` or specific capability names                  |
| **Circular dependencies**    | Module A imports Module B imports Module A (directly or via barrels)                  | Enforce unidirectional `app → features/*/api → shared`, extract contract   |
| **Config spill**             | App config mixed with source code                                                     | Move to `config/` directory (keep tool configs where tools expect them)    |

---

## Refactoring Decision Guide

Use progressive **Modular-Slice** scaling instead of switching architectures abruptly:

```
Is the project tiny (<30 files, single concern)?
├── Yes → Stay flat inside src/ (no slice ceremony needed)
└── No  → Are there framework-mandated roots (Next.js app/, Rails, Django)?
         ├── Yes → Keep framework root; organize domains as Modular-Slices inside/alongside it
         └── No  → Is the project >500 files / multi-team?
                   ├── Yes → Deep Modular-Slices (api/, domain/, use-cases/, infra/, internal/) or monorepo packages + boundary linter
                   └── No  → Lightweight Modular-Slices (features/<domain>/<subject>.<role>.<ext>) with explicit public/internal split
```

For existing legacy **Layered** codebases (`controllers/`, `services/`, `repositories/`):

- Do **not** auto-migrate untouched code — match existing placement or confirm migration via `ask_user`
- Isolate new capabilities as Modular-Slices when the user approves incremental strangler migration
- Enforce boundary linters (`dependency-cruiser`, `eslint-plugin-boundaries`, `import-linter`, `tach`, Go `internal/`, Rust crates) once a codebase exceeds ~200 files
