import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";

const [input, output] = process.argv.slice(2);
assert(input && output, "Usage: node tools/add-studio-probes.mjs SOURCEMAP.json NEW_TEST_SOURCEMAP.json");
const project = JSON.parse(readFileSync(input));
function scope(...path) {
  return path.reduce((node, name) => {
    const child = node.children.find(entry => entry.name === name);
    assert(child, name);
    return child;
  }, project);
}
for (const [parent, name, className, file] of [
  [scope("ReplicatedStorage", "Shared"), "StudioAcceptanceProbe", "ModuleScript", "ProbeShared.luau"],
  [scope("ServerScriptService"), "DallasAcceptanceServer", "Script", "AcceptanceServer.server.luau"],
  [scope("StarterPlayer", "StarterPlayerScripts"), "DallasAcceptanceClient", "LocalScript", "AcceptanceClient.client.luau"],
]) {
  assert(parent.children.every(child => child.name !== name), name);
  parent.children.push({ name, className, filePaths: ["tests/studio/" + file] });
}
writeFileSync(output, JSON.stringify(project, null, 2), { flag: "wx" });
