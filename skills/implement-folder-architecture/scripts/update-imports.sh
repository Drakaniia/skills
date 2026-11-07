#!/usr/bin/env bash
# update-imports.sh
# Update import paths after a file or directory move.
# Usage: ./update-imports.sh <old-path> <new-path> [target-dir] [--apply]
#
# Prefer a language-aware tool when one is available (IDE "move file" refactor,
# ts-morph, jscodeshift, rope, gopls, rust-analyzer) — they recompute relative
# paths and understand aliases. This script is the fallback for the simple case.
#
# What it does:
#   - Rewrites only IMPORT LINES, never identifiers, strings or comments:
#       JS/TS:  import/export ... from '...', require('...'), import('...'),
#               jest.mock('...') / vi.mock('...')
#       Python: lines starting with `from` or `import`
#   - JS/TS: rewrites a module specifier when it contains <old-path> as a whole
#     path segment run, e.g. 'src/utils/string_utils', '../../src/utils/x.js',
#     '@app/src/utils/string_utils/sub'. Pass the path the way your imports
#     spell it (e.g. utils/string_utils if imports use an '@/utils/...' alias).
#   - Python: rewrites the dotted module (src/utils/string_utils ->
#     src.utils.string_utils), and also the form without a leading `src.` for
#     src-layout projects.
#   - Skips node_modules, .git, dist, build, vendor, .venv, __pycache__.
#
# What it does NOT do:
#   - Recompute relative imports ('./x', '../x', `from .x import`). Those are
#     listed at the end as "check by hand".
#   - Handle languages other than Python and JS/TS (see find-consumers.sh for
#     finding consumers in other languages).
#
# DRY-RUN by default: prints a unified diff of what would change.
# Pass --apply to write the changes. Always build, type-check and test after.

set -euo pipefail

OLD_PATH="${1:-}"
NEW_PATH="${2:-}"
TARGET_DIR="${3:-.}"
APPLY="${4:-}"

usage() {
  echo "Usage: $0 <old-path> <new-path> [target-dir] [--apply]"
  echo ""
  echo "Rewrites import paths after a file move (Python and JS/TS)."
  echo "Without --apply: dry-run (prints a diff of what would change)"
  echo "With --apply:    writes the changes"
  echo ""
  echo "Examples:"
  echo "  $0 src/utils/string_utils src/features/users/string_utils ."
  echo "  $0 src/utils/string_utils src/features/users/string_utils . --apply"
}

if [ -z "$OLD_PATH" ] || [ -z "$NEW_PATH" ]; then
  usage
  exit 1
fi

if [ -n "$APPLY" ] && [ "$APPLY" != "--apply" ]; then
  echo "Error: unknown option '$APPLY' (expected --apply)" >&2
  exit 1
fi

if [ ! -d "$TARGET_DIR" ]; then
  echo "Error: '$TARGET_DIR' is not a directory" >&2
  exit 1
fi

# Normalise: drop leading ./ and trailing / and a source-file extension.
normalise() {
  printf '%s' "$1" | sed -E 's|^\./||; s|/+$||; s/\.(py|js|jsx|ts|tsx|mjs|cjs|mts|cts)$//'
}
OLD_PATH=$(normalise "$OLD_PATH")
NEW_PATH=$(normalise "$NEW_PATH")

if [ "$OLD_PATH" = "$NEW_PATH" ]; then
  echo "Error: old and new paths are the same" >&2
  exit 1
fi

# Substitutions use a control character as the sed delimiter, so a path may
# contain any printable character without breaking the expression.
D=$'\001'

# Escape a string for use inside an ERE pattern / a sed replacement.
re_escape() { printf '%s' "$1" | sed -e 's/[][\.*^$|+?(){}]/\\&/g'; }
rep_escape() { printf '%s' "$1" | sed -e 's/[\&]/\\&/g'; }

OLD_JS=$(re_escape "$OLD_PATH")
NEW_JS=$(rep_escape "$NEW_PATH")

OLD_MOD_RAW=$(printf '%s' "$OLD_PATH" | tr '/' '.')
NEW_MOD_RAW=$(printf '%s' "$NEW_PATH" | tr '/' '.')
OLD_MOD=$(re_escape "$OLD_MOD_RAW")
NEW_MOD=$(rep_escape "$NEW_MOD_RAW")

# src-layout projects import without the leading `src.` package.
OLD_MOD_NOSRC=""
NEW_MOD_NOSRC=""
case "$OLD_MOD_RAW" in
  src.*)
    OLD_MOD_NOSRC=$(re_escape "${OLD_MOD_RAW#src.}")
    NEW_MOD_NOSRC=$(rep_escape "${NEW_MOD_RAW#src.}")
    ;;
esac

EXCLUDES="--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist \
--exclude-dir=build --exclude-dir=vendor --exclude-dir=.venv \
--exclude-dir=__pycache__ --exclude-dir=.next --exclude-dir=coverage"

# Lines that can carry a JS/TS module specifier.
JS_LINE='(^|[^A-Za-z0-9_$])(from|require|import|mock)[[:space:]]*\(?[[:space:]]*["'"'"']'
# A specifier containing OLD_PATH bounded by a quote or "/" on the left and a
# quote, an extension + quote, or "/" on the right.
JS_SUB="s${D}([\"'/])${OLD_JS}((\\.[A-Za-z]+)?[\"']|/)${D}\\1${NEW_JS}\\2${D}g"

PY_LINE='^[[:space:]]*(from|import)[[:space:]]'
py_subs() {
  # $1 = old (escaped), $2 = new (escaped). Module must be preceded by space or
  # comma and followed by a non-identifier char (a "." keeps submodules) or EOL.
  printf 's%s([[:space:],])%s([^A-Za-z0-9_])%s\\1%s\\2%sg; s%s([[:space:],])%s$%s\\1%s%s' \
    "$D" "$1" "$D" "$2" "$D" "$D" "$1" "$D" "$2" "$D"
}
PY_SCRIPT="/${PY_LINE}/ { $(py_subs "$OLD_MOD" "$NEW_MOD"); }"
if [ -n "$OLD_MOD_NOSRC" ]; then
  PY_SCRIPT="${PY_SCRIPT}
/${PY_LINE}/ { $(py_subs "$OLD_MOD_NOSRC" "$NEW_MOD_NOSRC"); }"
fi
JS_SCRIPT="/${JS_LINE}/ ${JS_SUB}"

echo "=== Import Update: $OLD_PATH → $NEW_PATH ==="
if [ "$APPLY" = "--apply" ]; then
  echo "Mode: APPLY (will modify files)"
else
  echo "Mode: DRY-RUN (no changes made, pass --apply to apply)"
fi
echo ""

TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
changed=0

# process <sed-script> <grep-fixed-needle> <include globs...>
process() {
  local script="$1" needle="$2"
  shift 2
  local files
  # shellcheck disable=SC2086
  files=$(grep -rlF $EXCLUDES "$@" -e "$needle" "$TARGET_DIR" 2>/dev/null || true)
  [ -n "$files" ] || return 0
  while IFS= read -r file; do
    sed -E "$script" "$file" > "$TMP"
    if cmp -s "$file" "$TMP"; then
      continue
    fi
    changed=$((changed + 1))
    if [ "$APPLY" = "--apply" ]; then
      echo "Updating: $file"
      cat "$TMP" > "$file"
    else
      diff -u "$file" "$TMP" | sed -e "1s|.*|--- $file|" -e "2s|.*|+++ $file (updated)|" || true
      echo ""
    fi
  done <<EOF
$files
EOF
}

process "$JS_SCRIPT" "$OLD_PATH" \
  --include='*.js' --include='*.jsx' --include='*.ts' --include='*.tsx' \
  --include='*.mjs' --include='*.cjs' --include='*.mts' --include='*.cts' \
  --include='*.vue' --include='*.svelte'

PY_NEEDLE="$OLD_MOD_RAW"
if [ -n "$OLD_MOD_NOSRC" ]; then
  PY_NEEDLE="${OLD_MOD_RAW#src.}"
fi
process "$PY_SCRIPT" "$PY_NEEDLE" --include='*.py' --include='*.pyi'

# Relative imports are not rewritten: list the ones that may point at the
# moved module so they can be fixed by hand.
OLD_NAME=$(basename "$OLD_PATH")
OLD_NAME_RE=$(re_escape "$OLD_NAME")
# shellcheck disable=SC2086
relative=$(grep -rnE $EXCLUDES \
  --include='*.js' --include='*.jsx' --include='*.ts' --include='*.tsx' \
  --include='*.mjs' --include='*.cjs' --include='*.mts' --include='*.cts' \
  --include='*.vue' --include='*.svelte' --include='*.py' --include='*.pyi' \
  -e "[\"']\\.\\.?/([^\"']*/)?${OLD_NAME_RE}([./\"'])" \
  -e "^[[:space:]]*from[[:space:]]+\\.+([A-Za-z0-9_.]*\\.)?${OLD_NAME_RE}([[:space:].]|$)" \
  "$TARGET_DIR" 2>/dev/null || true)

echo ""
if [ "$changed" -eq 0 ]; then
  echo "No absolute/aliased imports of '$OLD_PATH' found."
elif [ "$APPLY" = "--apply" ]; then
  echo "✅ Updated $changed file(s)."
else
  echo "$changed file(s) would change. Run with --apply to write them."
fi

if [ -n "$relative" ]; then
  echo ""
  echo "⚠️  Relative imports that may reference '$OLD_NAME' — NOT rewritten, check by hand:"
  printf '%s\n' "$relative" | sed 's/^/  /'
fi

echo ""
echo "Next: run the build, type checker and tests, and review the full diff."
echo "=== Import update complete ==="
