# Execution Checklist

Tick-list for a full migration run under [SKILL.md](../SKILL.md).


## Pre-Migration

- [ ] Read the audit report (or gathered user's architecture requirements)
- [ ] Identified project language, framework, naming convention
- [ ] Identified build command and test runner
- [ ] Verified current state builds and tests pass
- [ ] Committed current state (clean working tree)

## Phase 1: Quick Cleanup

- [ ] Removed empty/dead directories
- [ ] Consolidated doc files into `docs/`
- [ ] Standardized naming conventions per directory
- [ ] Removed compiled/binaries from source tree
- [ ] Updated barrel files for renamed files
- [ ] Verified build and tests pass
- [ ] Committed Phase 1 changes

## Phase 2: File Refactoring

For each oversized file:

- [ ] Identified natural module boundaries
- [ ] Created new module files
- [ ] Moved code into new files preserving public API
- [ ] Updated existing barrel files (created new ones only if the project uses barrels)
- [ ] Updated all consumer import paths
- [ ] Verified build and tests pass
- [ ] Committed file split

For each misplaced file:

- [ ] Moved file to correct location
- [ ] Updated imports in moved file
- [ ] Updated imports in all consumers
- [ ] Updated barrel files
- [ ] Verified build and tests pass
- [ ] Committed file move

## Phase 3: Structural Refactoring

For each bloated directory:

- [ ] Created subdirectories by domain
- [ ] Moved files in batches (3-5 at a time)
- [ ] Updated imports after each batch
- [ ] Created barrel files for new subdirectories (only if the project uses barrels)
- [ ] Updated parent barrel files (if any)
- [ ] Verified build and tests pass after each batch
- [ ] Committed directory split

For deeply nested paths:

- [ ] Collapsed one level at a time
- [ ] Updated all import paths
- [ ] Removed empty intermediate directories
- [ ] Verified build and tests pass after each collapse
- [ ] Committed each flattening step

For architecture migration (if applicable):

- [ ] Created target directory skeleton
- [ ] Moved one feature at a time
- [ ] Updated all import paths per feature
- [ ] Created feature entry points/barrels (only if the project uses them)
- [ ] Removed old empty directories
- [ ] Verified build and tests pass after each feature move
- [ ] Committed each feature migration

## Post-Migration

- [ ] Final full build passes
- [ ] Full test suite passes
- [ ] No remaining references to old paths
- [ ] All barrel files are up to date
- [ ] No empty directories remain
- [ ] All changes committed with descriptive messages
- [ ] Informed user that `folder-architecture` skill is now active
