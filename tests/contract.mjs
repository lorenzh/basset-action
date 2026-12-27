import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { resolve } from "node:path";

const engine = resolve(process.argv[2]);
const { parse } = createRequire(resolve(engine, "package.json"))("yaml");
const read = (file) => readFileSync(file, "utf8");
const manifest = JSON.parse(read("release.json"));
const upstream = parse(read(resolve(engine, "action.yml")));
const wrapper = parse(read("action.yml"));
const [guard, project] = wrapper.runs.steps;
const names = (object) => Object.keys(object).sort();
assert.match(manifest.revision, /^[0-9a-f]{40}$/);
const git = (...args) => execFileSync("git", ["-C", engine, ...args], { encoding: "utf8" }).trim();
assert.equal(git("rev-parse", "HEAD"), manifest.revision);
git("merge-base", "--is-ancestor", manifest.revision, "origin/main");
assert.equal(wrapper.runs.steps.length, 2);
assert.equal(project.uses, "lorenzh/basset@" + manifest.revision);
assert.equal(project.id, "project");
assert.equal(guard.run, 'bash "$GITHUB_ACTION_PATH/scripts/guard.sh"');
assert.deepEqual(names(project.with), names(upstream.inputs));
for (const name of names(upstream.inputs)) {
  assert.deepEqual(wrapper.inputs[name], upstream.inputs[name]);
  assert.equal(project.with[name], "${{ inputs." + name + " }}");
}
assert.deepEqual(names(wrapper.outputs), ["events", "json", "junit", "plan", "report"]);
assert.deepEqual(wrapper.outputs, upstream.outputs);
const removed = [
  "adapters", "agents", "anthropic-api-key", "cache-key", "cli-path", "fixture-script",
  "gate", "history", "max-runs", "prices", "repetitions", "review", "timeout-seconds",
];
assert.deepEqual(names(wrapper.inputs).filter(k => !(k in project.with)), removed);
for (const key of removed) {
  assert.equal(wrapper.inputs[key].default, "");
  const condition = guard.env[key === "gate" ? "OLD_GATE" : "OLD_INPUTS"];
  assert.ok(condition.includes("inputs." + key + " != ''"), key);
}
const defaults = { OLD_GATE: "false", OLD_INPUTS: "false", MODE: "incremental",
  SCOPE: "affected", PLAN_ONLY: "true", AUTO_RESTORE: "false" };
for (const [changes, status, message] of [
  [{}, 0, ""], [{ MODE: "full", SCOPE: "all" }, 0, ""],
  [{ OLD_GATE: "true" }, 2, "quality check"], [{ OLD_INPUTS: "true" }, 2, "v0 inputs"],
  [{ MODE: "retry" }, 2, "Retry"], [{ SCOPE: "changed" }, 2, "scope"],
  [{ SCOPE: "failed" }, 2, "scope"], [{ PLAN_ONLY: "false" }, 2, "dry-run"],
  [{ AUTO_RESTORE: "true" }, 2, "latest-main"],
]) {
  const result = spawnSync("bash", ["scripts/guard.sh"], {
    encoding: "utf8", env: { PATH: process.env.PATH, ...defaults, ...changes },
  });
  assert.equal(result.status, status);
  assert.ok(result.stderr.includes(message));
}
console.log("Verified Basset revision, inputs, outputs and migration checks.");
