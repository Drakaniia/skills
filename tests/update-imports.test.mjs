import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import {
  mkdtempSync,
  mkdirSync,
  writeFileSync,
  readFileSync,
  copyFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const SCRIPT = join(
  ROOT,
  "skills",
  "implement-folder-architecture",
  "scripts",
  "update-imports.sh",
);

const hasBash = spawnSync("bash", ["-c", "true"]).status === 0;

const JS_BEFORE = [
  'import { slug } from "src/utils/string_utils";',
  "import x from '../../src/utils/string_utils.js';",
  'export { y } from "src/utils/string_utils/sub";',
  'import { z } from "src/utils/string_utils_extra";',
  "jest.mock('src/utils/string_utils');",
  "import rel from './string_utils';",
  'const path = "src/utils/string_utils";',
  "const string_utils = 1;",
  "",
].join("\n");

const JS_AFTER = [
  'import { slug } from "src/features/users/string_utils";',
  "import x from '../../src/features/users/string_utils.js';",
  'export { y } from "src/features/users/string_utils/sub";',
  'import { z } from "src/utils/string_utils_extra";',
  "jest.mock('src/features/users/string_utils');",
  "import rel from './string_utils';",
  'const path = "src/utils/string_utils";',
  "const string_utils = 1;",
  "",
].join("\n");

const PY_BEFORE = [
  "from src.utils.string_utils import slug",
  "import utils.string_utils as su",
  "from utils.string_utils_extra import q",
  "from .string_utils import a",
  "string_utils = 'src.utils.string_utils'",
  "",
].join("\n");

const PY_AFTER = [
  "from src.features.users.string_utils import slug",
  "import features.users.string_utils as su",
  "from utils.string_utils_extra import q",
  "from .string_utils import a",
  "string_utils = 'src.utils.string_utils'",
  "",
].join("\n");

const VENDORED = 'import { slug } from "src/utils/string_utils";\n';

// The script is copied into the fixture and run with relative paths, so the
// test works with any bash (Linux, macOS, Git Bash, WSL) without translating
// Windows paths.
function fixture() {
  const dir = mkdtempSync(join(tmpdir(), "ch-imports-"));
  mkdirSync(join(dir, "src", "app"), { recursive: true });
  mkdirSync(join(dir, "node_modules", "pkg"), { recursive: true });
  writeFileSync(join(dir, "src", "app", "main.ts"), JS_BEFORE);
  writeFileSync(join(dir, "src", "app", "main.py"), PY_BEFORE);
  writeFileSync(join(dir, "node_modules", "pkg", "index.js"), VENDORED);
  copyFileSync(SCRIPT, join(dir, "update-imports.sh"));
  return dir;
}

function run(dir, ...extra) {
  return spawnSync(
    "bash",
    [
      "update-imports.sh",
      "src/utils/string_utils",
      "src/features/users/string_utils",
      "src",
      ...extra,
    ],
    { cwd: dir, encoding: "utf8" },
  );
}

const read = (dir, ...p) => readFileSync(join(dir, ...p), "utf8");

test(
  "update-imports: dry run changes nothing and shows the diff",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = fixture();
    const r = run(dir);
    assert.equal(r.status, 0, r.stderr);
    assert.equal(read(dir, "src", "app", "main.ts"), JS_BEFORE);
    assert.equal(read(dir, "src", "app", "main.py"), PY_BEFORE);
    assert.match(r.stdout, /DRY-RUN/);
    assert.match(r.stdout, /\+import \{ slug \} from "src\/features\/users\/string_utils";/);
    assert.match(r.stdout, /2 file\(s\) would change/);
  },
);

test(
  "update-imports: --apply rewrites only import lines",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = fixture();
    const r = run(dir, "--apply");
    assert.equal(r.status, 0, r.stderr);
    assert.equal(read(dir, "src", "app", "main.ts"), JS_AFTER);
    assert.equal(read(dir, "src", "app", "main.py"), PY_AFTER);
  },
);

test(
  "update-imports: skips node_modules even when it is inside the target",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = fixture();
    const r = spawnSync(
      "bash",
      [
        "update-imports.sh",
        "src/utils/string_utils",
        "src/features/users/string_utils",
        ".",
        "--apply",
      ],
      { cwd: dir, encoding: "utf8" },
    );
    assert.equal(r.status, 0, r.stderr);
    assert.equal(read(dir, "node_modules", "pkg", "index.js"), VENDORED);
    assert.equal(read(dir, "src", "app", "main.ts"), JS_AFTER);
  },
);

test(
  "update-imports: lists relative imports instead of rewriting them",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = fixture();
    const r = run(dir, "--apply");
    assert.equal(r.status, 0, r.stderr);
    assert.match(r.stdout, /NOT rewritten, check by hand/);
    assert.match(r.stdout, /main\.ts:6:import rel from '\.\/string_utils';/);
    assert.match(r.stdout, /main\.py:4:from \.string_utils import a/);
  },
);

test(
  "update-imports: rejects an unknown fourth argument",
  { skip: !hasBash && "bash not available" },
  () => {
    const dir = fixture();
    const r = run(dir, "--aply");
    assert.notEqual(r.status, 0);
    assert.equal(read(dir, "src", "app", "main.ts"), JS_BEFORE);
  },
);
