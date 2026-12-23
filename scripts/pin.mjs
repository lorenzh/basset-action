import { readFileSync, writeFileSync } from "node:fs";
import assert from "node:assert/strict";

const [bump, cli, digest, revision] = process.argv.slice(2);
const stable = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;
const file = new URL("../release.json", import.meta.url);
const current = JSON.parse(readFileSync(file, "utf8"));
assert.match(current.version, stable);
assert.match(cli, stable);
assert.match(digest, /^[a-f0-9]{128}$/);
assert.match(revision, /^[a-f0-9]{40}$/);
const parts = current.version.split(".").map(Number);
if (bump !== "current") {
  const index = ["major", "minor", "patch"].indexOf(bump);
  assert(index >= 0, "Invalid action version increment");
  parts[index]++;
  parts.fill(0, index + 1);
}
assert(parts.every(Number.isSafeInteger));
const version = parts.join(".");
writeFileSync(file, JSON.stringify({ version, cli, digest, revision }, null, 2) + "\n");
console.log(version);
