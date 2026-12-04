import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync, copyFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SCRIPT = join(
  ROOT,
  "skills",
  "folder-architecture",
  "scripts",
  "check-directory-health.sh",
);

const hasBash = spawnSync("bash", ["-c", "true"]).status === 0;

function makeWorkspace(setup) {
  const dir = mkdtempSync(join(tmpdir(), "ch-health-"));
  copyFileSync(SCRIPT, join(dir, "check-directory-health.sh"));
  mkdirSync(join(dir, "src"), { recursive: true });
  setup(dir);
  return dir;
}

function runCheck(dir, target = "src", maxFiles = "30", maxDepth = "4") {
  return spawnSync(
    "bash",
    ["check-directory-health.sh", target, maxFiles, maxDepth],
    { cwd: dir, encoding: "utf8" },
  );
}

test(
  "directory-health: clean Modular-Slice project passes",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = makeWorkspace((d) => {
      mkdirSync(join(d, "src", "features", "billing", "domain"), {
        recursive: true,
      });
      mkdirSync(join(d, "src", "features", "billing", "api"), {
        recursive: true,
      });
      writeFileSync(
        join(d, "src", "features", "billing", "api", "billing.contract.ts"),
        'export { calcTotal } from "../domain/invoice.domain";\n',
      );
      writeFileSync(
        join(d, "src", "features", "billing", "domain", "invoice.domain.ts"),
        "export const calcTotal = (n: number) => n;\n",
      );
    });

    const r = runCheck(dir);
    assert.equal(r.status, 0, `${r.stdout}\n${r.stderr}`);
    assert.match(r.stdout, /Directory is healthy/);
  },
);

test(
  "directory-health: detects wildcard export * barrels",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = makeWorkspace((d) => {
      mkdirSync(join(d, "src", "features", "billing"), { recursive: true });
      writeFileSync(
        join(d, "src", "features", "billing", "index.ts"),
        "export * from './invoice.service';\n",
      );
    });

    const r = runCheck(dir);
    assert.notEqual(r.status, 0);
    assert.match(r.stdout, /Wildcard 'export \*' barrel/);
  },
);

test(
  "directory-health: detects cross-slice internal/ imports while allowing self internal/",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = makeWorkspace((d) => {
      mkdirSync(join(d, "src", "features", "billing", "internal"), {
        recursive: true,
      });
      mkdirSync(join(d, "src", "features", "orders", "use-cases"), {
        recursive: true,
      });
      // Allowed: billing importing its own internal helper
      writeFileSync(
        join(d, "src", "features", "billing", "billing.service.ts"),
        "import { round } from './internal/tax-rounding';\n",
      );
      // Forbidden: orders importing billing's internal helper
      writeFileSync(
        join(
          d,
          "src",
          "features",
          "orders",
          "use-cases",
          "create-order.use-case.ts",
        ),
        "import { round } from 'src/features/billing/internal/tax-rounding';\n",
      );
    });

    const r = runCheck(dir);
    assert.notEqual(r.status, 0);
    assert.match(r.stdout, /Cross-slice internal\/ import leaks/);
    assert.doesNotMatch(r.stdout, /billing\.service\.ts/);
    assert.match(r.stdout, /create-order\.use-case\.ts/);
  },
);

test(
  "directory-health: flags catch-all filenames and per-directory bloat accurately",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = makeWorkspace((d) => {
      mkdirSync(join(d, "src", "shared"), { recursive: true });
      writeFileSync(join(d, "src", "shared", "utils.ts"), "export {};\n");
      for (let i = 0; i < 6; i++) {
        writeFileSync(join(d, "src", "shared", `mod-${i}.ts`), "export {};\n");
      }
    });

    // Limit 5 files/dir -> shared/ has 7 files -> should fail
    const r = runCheck(dir, "src", "5", "4");
    assert.notEqual(r.status, 0);
    assert.match(r.stdout, /Directory file count exceeds 5/);
    assert.match(r.stdout, /catch-all \/ contention-hotspot filenames/);
    assert.match(r.stdout, /utils\.ts/);
  },
);
