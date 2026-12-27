import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";

const [mode] = process.argv.slice(2);
const read = (file) => readFileSync(file, "utf8");
const manifest = JSON.parse(read("release.json"));
const { revision, version } = manifest;
assert.deepEqual(Object.keys(manifest).sort(), ["revision", "version"]);
assert.match(revision, /^[a-f0-9]{40}$/);
assert.equal(read("action.yml").split("\n").filter(line =>
  line.trim() === "uses: lorenzh/basset@" + revision).length, 1);

function next(current, bump) {
  assert.match(current, /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/);
  const index = ["major", "minor", "patch"].indexOf(bump);
  assert(index >= 0, "Invalid action version increment");
  const parts = current.split(".").map(Number);
  assert(parts[0] > 0 || index === 0, "The project interface requires a major release");
  parts[index]++;
  parts.fill(0, index + 1);
  assert(parts.every(Number.isSafeInteger));
  return parts.join(".");
}

if (mode === "verify") {
  const prior = JSON.parse(execFileSync("git", ["show", "HEAD^1:release.json"], { encoding: "utf8" }));
  const bump = /^<!-- bump: (major|minor|patch) -->$/.exec(read("CHANGELOG.md").split("\n")[2])?.[1];
  assert.equal(prior.revision, revision, "Change the source pin in a separate reviewed PR");
  assert.equal(version, next(prior.version, bump));
  console.log(version);
} else {
  manifest.version = next(version, mode);
  writeFileSync("release.json", JSON.stringify(manifest, null, 2) + "\n");
  console.log(manifest.version);
}
