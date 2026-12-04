import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync, execFileSync } from "node:child_process";
import { statSync, readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");

// The four skills that get per-skill copies, and the two files they copy.
// Mirrors _shared/scripts/sync-references.sh.
const SYNCED_SKILLS = [
  "audit-codebase",
  "code-design",
  "folder-architecture",
  "implement-folder-architecture",
];
const SYNCED_REFS = ["ORGANIZATION-PATTERNS.md", "SPLITTING-GUIDE.md"];

// No --ignore-scripts: prepack must run, because "does a plain pack include the
// generated references" is the entire question. Skipping scripts would make
// this pass even with the bug, and the bug is that a checkout without the
// generated files publishes an incomplete tarball.
function packFileList() {
  const r = spawnSync("npm pack --dry-run --json", {
    cwd: ROOT,
    encoding: "utf8",
    shell: true,
  });
  assert.equal(r.status, 0, `npm pack --dry-run failed: ${r.stderr}`);
  // build.mjs keeps its progress on stderr precisely so this parses.
  let parsed;
  try {
    parsed = JSON.parse(r.stdout);
  } catch {
    assert.fail(
      `npm pack --json did not emit clean JSON on stdout:\n${r.stdout}`,
    );
  }
  // `npm pack --json` has shipped three shapes: npm 11 returns an array,
  // npm 12 returns an object keyed by package name. CI installs npm@latest, so
  // find the tarball entry by its file list instead of pinning a shape.
  const candidates = Array.isArray(parsed)
    ? parsed
    : parsed && Array.isArray(parsed.files)
      ? [parsed]
      : Object.values(parsed ?? {});
  const info = candidates.find((e) => e && Array.isArray(e.files));
  assert.ok(
    info,
    `npm pack --json reported no file list:\n${r.stdout.slice(0, 300)}`,
  );
  return new Map(info.files.map((f) => [f.path, f.size]));
}

// `npm pack` runs on every assert below, not per test: a dry-run pack spawns
// npm, runs prepack (which shells out to bash and sync-references.sh) and
// re-reads the whole tree, so paying for it three times buys nothing.
const FILES = /* @__PURE__ */ (() => packFileList())();

test("the tarball carries every generated per-skill reference", () => {
  for (const skill of SYNCED_SKILLS) {
    for (const ref of SYNCED_REFS) {
      const path = `skills/${skill}/references/${ref}`;
      assert.ok(FILES.has(path), `missing from the published tarball: ${path}`);
    }
  }
});

test("each generated copy is the same size as its canonical source", () => {
  for (const ref of SYNCED_REFS) {
    const canonical = statSync(join(ROOT, "_shared", "references", ref)).size;
    for (const skill of SYNCED_SKILLS) {
      const path = `skills/${skill}/references/${ref}`;
      assert.equal(
        FILES.get(path),
        canonical,
        `${path} does not match _shared/references/${ref} — the sync is stale`,
      );
    }
  }
});

test("the generated copies are committed for git-based plugin installs", () => {
  // Claude Code and Codex marketplace installs clone the repo, not the tarball,
  // so a copy that is not tracked never reaches those users.
  const tracked = new Set(
    execFileSync("git", ["ls-files", "skills"], { cwd: ROOT, encoding: "utf8" })
      .split("\n")
      .filter(Boolean),
  );
  for (const skill of SYNCED_SKILLS) {
    for (const ref of SYNCED_REFS) {
      const path = `skills/${skill}/references/${ref}`;
      assert.ok(tracked.has(path), `not committed (git installs miss it): ${path}`);
    }
  }
});

test("prepack is what puts them there", () => {
  // prepack re-syncs before packing, so a tarball built from a stale checkout
  // still carries current copies. Assert the hook exists so removing it is a
  // deliberate act, not a tidy-up.
  const pkg = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8"));
  assert.match(
    pkg.scripts.prepack ?? "",
    /--sync-only/,
    "prepack must sync the references before packing",
  );
});
