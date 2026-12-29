#!/usr/bin/env node

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const read = (name) => fs.readFileSync(path.join(__dirname, "..", name), "utf8");
const manifest = JSON.parse(read("manifest.json"));
const readme = read("README.md");

assert.equal(manifest.schemaVersion, 1);
assert.equal(manifest.id, "io.github.acrogenesis.theme-scheduler");
for (const kind of ["service", "barWidget"]) {
  const file = manifest.entryPoints[kind];
  assert.match(file, /^[A-Za-z][A-Za-z0-9]*\.qml$/);
  assert.ok(read(file).trim(), `Empty entry point ${file}`);
}
const widget = read(manifest.entryPoints.barWidget);
assert.equal(widget.match(/\bmoduleName:\s*"([^"]+)"/)?.[1], manifest.id);
assert.match(widget, /\btarget:\s*root\.moduleName\b/);
for (const command of ["status", "enable", "disable", "applyNow"]) {
  const example = `omarchy-shell ${manifest.id} ${command}`;
  assert.ok(readme.includes(example), `Missing command in README: ${example}`);
}
if (process.env.GITHUB_REF_TYPE === "tag") {
  assert.equal(process.env.GITHUB_REF_NAME, `v${manifest.version}`);
}
console.log("ok - manifest, entry points, IPC target and README commands");
