# Phase 3: Structural Refactoring Procedures

Step-by-step procedures for the Phase 3 operations in [SKILL.md](../SKILL.md). Each step ends with the Import Refactoring Protocol in [IMPORTS-AND-BARRELS.md](IMPORTS-AND-BARRELS.md).

## Splitting Bloated Directories

For each directory exceeding the 30-file threshold:

**Step 1: Review the proposed structure**

Check the audit report's proposed after-tree. If no report exists, create a grouping plan:

- Group files by domain/feature/concern
- Name subdirectories using the project's naming convention

**Step 2: Create subdirectories**

```bash
mkdir -p src/utils/string-helpers
mkdir -p src/utils/date-helpers
mkdir -p src/utils/network
```

**Step 3: Move files in batches**

Move files in small batches (3-5 files at a time), updating imports after each batch:

1. `git mv` the files into the new subdirectory
2. Update import paths in the moved files (if any)
3. Update import paths in all files that import from the moved files
4. Update barrel files
5. Verify build passes
6. Repeat

**Step 4: Create barrel files for new subdirectories (only if the project uses them)**

If — and only if — the project already uses barrels for comparable directories, create one for each new subdirectory with 3+ public modules. Otherwise, have consumers import the module files directly:

| Language | Public entry point | Example content                                           |
| -------- | ------------------ | --------------------------------------------------------- |
| Python   | `__init__.py`      | `from .validation import validate_order`                  |
| JS/TS    | `public.ts` / `api/` (or existing `index.ts`) | `export { validateOrder } from './validation'` (never `export *`) |
| Rust     | `mod.rs` / `<mod>.rs` | `pub mod validation; pub use validation::validate_order;` |

**Step 5: Update parent barrel**

If the parent directory had a barrel file, update it to either:

- Re-export from subdirectory barrels (if preserving thin facade)
- Remove old re-exports and let consumers import from subdirectories directly

## Flattening Deep Nesting

For paths deeper than 4 levels:

**Step 1: Identify the target structure**

Plan a flatter tree by merging related directories:

```
Before:                              After:
app/modules/admin/settings/          app/modules/
└── permissions/                       ├── admin-settings/
    └── roles/                         └── admin-permissions/
```

**Step 2: Collapse one level at a time**

1. Identify two consecutive levels that can be merged
2. `git mv` files from child to parent
3. Update all import paths
4. Remove the now-empty child directory
5. Verify build passes
6. Repeat for remaining depth

**Step 3: Update imports** — all relative import paths that referenced the old nesting must be updated.

**Step 4: Update barrel files** — any `mod.rs`, `__init__.py`, or `index.ts` files affected by the flattening must be updated.

## Architecture Migration (e.g., Layered → Feature-First)

This is the most complex operation. Follow these steps:

**Step 1: Map current structure to target structure**

Create a mapping table:

| Current location                     | Target location                         |
| ------------------------------------ | --------------------------------------- |
| `src/controllers/user_controller.py` | `src/features/users/user_controller.py` |
| `src/models/user.py`                 | `src/features/users/user_model.py`      |
| `src/services/user_service.py`       | `src/features/users/user_service.py`    |

**Step 2: Create target directory skeleton**

```bash
mkdir -p src/features/users
mkdir -p src/features/billing
mkdir -p src/features/notifications
```

**Step 3: Move one feature at a time**

For each feature:

1. `git mv` all files belonging to that feature into the new directory
2. Update all import paths (in moved files + consumers)
3. Create a barrel file for the feature directory only if the project uses barrels (a feature's public entry point is fine; an internal re-export-everything barrel is not)
4. Verify build passes

**Step 4: Remove old directories that are now empty**

**Step 5: Update shared code**

Code that remains cross-cutting (e.g., logging, database connection, shared types) stays in `shared/` or is moved to `src/shared/`.

