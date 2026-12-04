#!/usr/bin/env bash
# check-directory-health.sh
# Check a directory against folder-architecture & Modular-Slice thresholds.
# Usage: ./check-directory-health.sh <target-dir> [max-files=30] [max-depth=4]
#
# Checks:
#   - Per-directory file count vs threshold (plus total file count)
#   - Relative nesting depth vs threshold
#   - Dumping ground directories (utils/, helpers/, shared/, common/, misc/)
#   - Contention-hotspot & catch-all filenames (types.*, constants.*, manager.*, etc.)
#   - Wildcard `export *` barrel files (index.{ts,tsx,js,jsx,mjs,cjs})
#   - Cross-slice `internal/` imports
#   - Root-level source files
#   - Naming convention consistency

set -euo pipefail

TARGET_DIR="${1:-}"
MAX_FILES="${2:-30}"
MAX_DEPTH="${3:-4}"

if [ -z "$TARGET_DIR" ] || [ ! -d "$TARGET_DIR" ]; then
  echo "Usage: $0 <target-dir> [max-files=30] [max-depth=4]"
  echo "Error: '$TARGET_DIR' is not a valid directory" >&2
  exit 1
fi

# Resolve inside TARGET_DIR so depth and relative paths are independent of caller cwd.
cd "$TARGET_DIR"

echo "=== Directory Health Check: $TARGET_DIR ==="
echo ""

issues=0

# 1. Per-directory file count check
echo "--- Directory File Counts (max $MAX_FILES/dir) ---"
bloated_dirs=""
total_files=0
while IFS= read -r dir; do
  [ -z "$dir" ] && continue
  count=$(find "$dir" -maxdepth 1 -type f 2>/dev/null | wc -l | tr -d ' ')
  total_files=$((total_files + count))
  if [ "$count" -gt "$MAX_FILES" ]; then
    bloated_dirs="${bloated_dirs}${dir}: ${count} files\n"
    issues=$((issues + 1))
  fi
done < <(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name __pycache__ -o -name dist -o -name build -o -name target \) -prune -o -type d -print 2>/dev/null)

if [ -n "$bloated_dirs" ]; then
  echo "🔴 BLOCKER: Directory file count exceeds $MAX_FILES:"
  printf "%b" "$bloated_dirs" | while IFS= read -r line; do [ -n "$line" ] && echo "  - $line"; done
else
  echo "✅ All directories have <= $MAX_FILES files ($total_files total files)"
fi
echo ""

# 2. Relative nesting depth check (below TARGET_DIR)
echo "--- Nesting Depth (max $MAX_DEPTH levels) ---"
max_nesting=$(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name __pycache__ -o -name dist -o -name build -o -name target \) -prune -o -type d -print 2>/dev/null | \
  awk -F/ '{ d = ($0 == ".") ? 0 : NF - 1; print d }' | \
  sort -rn | \
  head -1)
max_nesting=${max_nesting:-0}
if [ "$max_nesting" -gt "$MAX_DEPTH" ]; then
  echo "🔴 BLOCKER: $max_nesting levels deep (threshold: $MAX_DEPTH)"
  issues=$((issues + 1))
else
  echo "✅ Max nesting: $max_nesting levels (threshold: $MAX_DEPTH)"
fi
echo ""

# 3. Dumping ground directories
echo "--- Dumping Grounds ---"
dump_found=0
while IFS= read -r d; do
  [ -z "$d" ] && continue
  count=$(find "$d" -type f 2>/dev/null | wc -l | tr -d ' ')
  if [ "$count" -gt 0 ]; then
    base=$(basename "$d")
    if [ "$base" = "shared" ] && [ "$count" -le 15 ]; then
      echo "✅ shared/ has $count files (<= 15)"
    else
      echo "🟡 WARNING: $d has $count files — verify 3+ feature consumers & zero business logic"
      dump_found=1
    fi
  fi
done < <(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name __pycache__ -o -name dist -o -name build -o -name target \) -prune -o -type d \( -name utils -o -name helpers -o -name shared -o -name common -o -name misc \) -print 2>/dev/null)
if [ "$dump_found" -eq 0 ]; then
  echo "✅ No overgrown dumping grounds detected"
fi
echo ""

# 4. Contention-hotspot & catch-all filenames
echo "--- Catch-All & Contention-Hotspot Filenames ---"
catchall_files=$(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name __pycache__ -o -name dist -o -name build -o -name target \) -prune -o -type f \( \
  -name "utils.*" -o -name "helpers.*" -o -name "common.*" -o -name "misc.*" \
  -o -name "types.*" -o -name "constants.*" -o -name "manager.*" -o -name "processor.*" \
  \) -print 2>/dev/null | head -20)
if [ -n "$catchall_files" ]; then
  echo "🟡 WARNING: Generic catch-all / contention-hotspot filenames found (prefer <subject>.<role>.<ext>):"
  echo "$catchall_files" | while IFS= read -r f; do echo "  - $f"; done
else
  echo "✅ No catch-all filenames found"
fi
echo ""

# 5. Wildcard export * barrels
echo "--- Wildcard Barrels (export *) ---"
wildcard_barrels=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if grep -Eq '^[[:space:]]*export[[:space:]]+\*[[:space:]]+from[[:space:]]+' "$f" 2>/dev/null; then
    wildcard_barrels="${wildcard_barrels}${f}\n"
    issues=$((issues + 1))
  fi
done < <(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name dist -o -name build \) -prune -o -type f \( -name "index.ts" -o -name "index.tsx" -o -name "index.js" -o -name "index.jsx" -o -name "index.mjs" \) -print 2>/dev/null)
if [ -n "$wildcard_barrels" ]; then
  echo "🔴 BLOCKER: Wildcard 'export *' barrel files slow builds/tests and hide cycles:"
  printf "%b" "$wildcard_barrels" | while IFS= read -r f; do [ -n "$f" ] && echo "  - $f"; done
else
  echo "✅ No wildcard 'export *' barrels found"
fi
echo ""

# 6. Cross-slice internal/ imports
echo "--- Cross-Slice Internal Imports ---"
internal_leaks=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  # Detect relative reach-in across sibling dirs: ../<other-dir>/.../internal/
  if grep -Eq 'from[[:space:]]+["'\'']\.\./[^"'\''.]*/internal(/|["'\''])|import[[:space:]]+.*from[[:space:]]+["'\'']\.\./[^"'\''.]*/internal(/|["'\''])|require\(["'\'']\.\./[^"'\''.]*/internal(/|["'\''])' "$f" 2>/dev/null; then
    internal_leaks="${internal_leaks}${f} (relative reach into sibling internal/)\n"
    issues=$((issues + 1))
  fi
  # Detect absolute/alias features/<slice>/internal/ imports from outside that slice
  own_slice=""
  case "$f" in
    ./features/*/*|*/features/*/*)
      own_slice=$(printf "%s" "$f" | sed -n 's|.*features/\([^/]*\)/.*|\1|p')
      ;;
  esac
  while IFS= read -r target_slice; do
    [ -z "$target_slice" ] && continue
    if [ "$target_slice" != "$own_slice" ]; then
      internal_leaks="${internal_leaks}${f} -> features/${target_slice}/internal/\n"
      issues=$((issues + 1))
    fi
  done < <(grep -Eo 'features/[A-Za-z0-9_-]+/internal' "$f" 2>/dev/null | sed 's|features/\([^/]*\)/internal|\1|' | sort -u)
done < <(find . \( -name node_modules -o -name .git -o -name vendor -o -name .venv -o -name dist -o -name build \) -prune -o -type f \( -name "*.ts" -o -name "*.tsx" -o -name "*.js" -o -name "*.jsx" -o -name "*.mjs" -o -name "*.py" \) -print 2>/dev/null)
if [ -n "$internal_leaks" ]; then
  echo "🔴 BLOCKER: Cross-slice internal/ import leaks detected:"
  printf "%b" "$internal_leaks" | while IFS= read -r line; do [ -n "$line" ] && echo "  - $line"; done
else
  echo "✅ No cross-slice internal/ imports detected"
fi
echo ""

# 7. Root-level source check
echo "--- Root-Level Files ---"
root_files=$(find . -maxdepth 1 -type f \
  ! -name "README.md" \
  ! -name "readme.md" \
  ! -name "LICENSE" \
  ! -name "LICENSE*" \
  ! -name "package.json" \
  ! -name "package-lock.json" \
  ! -name "yarn.lock" \
  ! -name "pnpm-lock.yaml" \
  ! -name "tsconfig*.json" \
  ! -name "Cargo.toml" \
  ! -name "Cargo.lock" \
  ! -name "go.mod" \
  ! -name "go.sum" \
  ! -name "pyproject.toml" \
  ! -name "requirements*.txt" \
  ! -name "Makefile" \
  ! -name "Dockerfile" \
  ! -name "docker-compose*.yml" \
  ! -name ".gitignore" \
  ! -name "*.md" \
  ! -name ".env*" \
  ! -name ".eslintrc*" \
  ! -name "eslint.config.*" \
  ! -name "biome.json" \
  ! -name "vite.config.*" \
  2>/dev/null | head -10)
if [ -n "$root_files" ]; then
  echo "🟡 WARNING: Non-exempt files at target root (ok if target is already src/):"
  echo "$root_files" | while IFS= read -r f; do echo "  - $(basename "$f")"; done
else
  echo "✅ No unexpected source files at target root"
fi
echo ""

# 8. Naming consistency check
echo "--- Naming Conventions (target root level) ---"
snake=0
kebab=0
camel=0
pascal=0
while IFS= read -r f; do
  name=$(basename "$f")
  case "$name" in
    .*) continue ;;
    *_*) snake=$((snake + 1)) ;;
    *-*) kebab=$((kebab + 1)) ;;
    [a-z]*[A-Z]*) camel=$((camel + 1)) ;;
    [A-Z]*) pascal=$((pascal + 1)) ;;
  esac
done < <(find . -maxdepth 1 -type f 2>/dev/null)

echo "  snake_case: $snake  kebab-case: $kebab  camelCase: $camel  PascalCase: $pascal"
if [ "$snake" -gt 0 ] || [ "$kebab" -gt 0 ] || [ "$camel" -gt 0 ] || [ "$pascal" -gt 0 ]; then
  dominant="$snake"
  dominant_name="snake_case"
  for pair in "$kebab:kebab-case" "$camel:camelCase" "$pascal:PascalCase"; do
    count="${pair%%:*}"
    name="${pair##*:}"
    if [ "$count" -gt "$dominant" ]; then
      dominant="$count"
      dominant_name="$name"
    fi
  done
  echo "  Dominant convention: $dominant_name ($dominant files)"
fi
echo ""

if [ "$issues" -gt 0 ]; then
  echo "⚠️  Found $issues blocker issue(s) — fix before scaling further."
  exit 1
else
  echo "✅ Directory is healthy — ready for new files."
fi
echo ""
echo "=== Check complete ==="
