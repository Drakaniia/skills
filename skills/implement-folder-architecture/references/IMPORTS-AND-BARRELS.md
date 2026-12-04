# Import Refactoring & Barrel Files

Run the Import Refactoring Protocol after **every** file move or rename made under [SKILL.md](../SKILL.md).

## Import Refactoring Protocol

After any file move or rename, follow this exact protocol:

### Step 1: Find All Consumers

Search for all files that reference the moved file by its old path. The bundled [../scripts/find-consumers.sh](../scripts/find-consumers.sh) `<module-path> [target-dir]` (needs `bash`) runs these searches for every language below; or run them by hand:

| Language | Search Pattern                                                                 |
| -------- | ------------------------------------------------------------------------------ |
| Python   | `grep -r "from .*<old_path>" --include="*.py"`                                 |
| JS/TS    | `grep -r "from ['\"]\\.\\.*/<old_path>" --include="*.{ts,tsx,js,jsx}"`         |
| Go       | `grep -r "\"<module>/<old_package>\"" --include="*.go"`                        |
| Rust     | `grep -r "use crate::<old_path>" --include="*.rs"`                             |
| Java     | `grep -r "import <old_package>" --include="*.java"`                            |
| C#       | `grep -r "using <old_namespace>" --include="*.cs"`                             |
| Ruby     | `grep -r "require.*<old_path>\|require_relative.*<old_path>" --include="*.rb"` |
| PHP      | `grep -r "use <old_namespace>" --include="*.php"`                              |

### Step 2: Update Imports

**Prefer language-aware tools.** They rewrite only real import references and recompute relative paths correctly:

| Language   | Preferred tool                                                                                     |
| ---------- | -------------------------------------------------------------------------------------------------- |
| JS/TS      | IDE "Move file" refactor (VS Code/WebStorm, via the TS language server), `ts-morph`, `jscodeshift` |
| Python     | IDE "Move module" refactor (PyCharm, Pylance), `rope`, `libcst` codemods                            |
| Go         | `gopls` rename/move, `gomvpkg`                                                                     |
| Rust       | rust-analyzer "move module" / rename                                                               |
| Java/Kotlin| IntelliJ "Move class/package", OpenRewrite                                                         |
| C#         | Rider/Visual Studio "Move to namespace"                                                            |

When none is available, the bundled [../scripts/update-imports.sh](../scripts/update-imports.sh) handles the simple case for Python and JS/TS: it only rewrites `import`/`from`/`require` lines that reference the old path, is a dry run by default, and **does not recompute relative paths (`../foo`)** — fix those by hand. Always run the build, type checker and tests afterwards, and review the full diff.

For each consumer, update the import path:

- **Relative imports**: Compute the new relative path from consumer to target
- **Absolute imports**: Update the absolute module/package path
- **Barrel imports**: If importing through a barrel, update barrel first

### Step 3: Verify No Orphaned References

After all updates, confirm no file in the project still references the old path:

```bash
grep -r "<old_path_keyword>" --include="*.py" --include="*.ts" --include="*.js" --include="*.go" --include="*.rs" --include="*.java" --include="*.cs" --include="*.rb" --include="*.php" .
```

## Barrel File Management

### When to Create Barrel Files

Follow the project. In JS/TS especially, internal re-export barrels slow builds and tests, hurt tree-shaking, and are a common source of circular imports — many large codebases ban them.

| Condition                                                    | Action                                    |
| ------------------------------------------------------------ | ----------------------------------------- |
| Moving files from/to a directory that has a barrel           | Update the barrel to reflect new paths    |
| Project already uses barrels for comparable directories      | Create one for new directories with 3+ public modules |
| JS/TS project without barrels, or linting against them       | Do not create one; import modules directly |
| Python package / Rust module                                 | Keep `__init__.py` / `mod.rs` correct as the module system requires |
| Library package entry point (`exports` in `package.json`)    | Keep it — it is the public API           |

### Barrel File Content by Language

**Python** (`__init__.py`):

```python
from .module_a import PublicSymbolA
from .module_b import PublicSymbolB

__all__ = ["PublicSymbolA", "PublicSymbolB"]
```

**JavaScript/TypeScript** (`index.ts`):

```typescript
export { PublicSymbolA } from "./module-a";
export { PublicSymbolB } from "./module-b";
```

**Rust** (`mod.rs`):

```rust
pub mod module_a;
pub mod module_b;

pub use module_a::PublicSymbolA;
pub use module_b::PublicSymbolB;
```

**Go**: No barrel file needed — same-package visibility is automatic.

**Java/C#/Ruby/PHP**: Barrel files are not standard. Use import comments or documentation instead.

### Barrel File Update Checklist

After each structural change:

- [ ] Check if the moved/created directory already has a barrel file
- [ ] If yes, add/update re-exports for the affected symbols
- [ ] If no, check if 3+ public modules now exist in the directory
- [ ] Remove re-exports from barrel files for symbols that were moved out
- [ ] Verify consumers can still import through the barrel

