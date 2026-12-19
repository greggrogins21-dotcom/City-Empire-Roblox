import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { posix } from "node:path";

const [, , sourcemap, ...flags] = process.argv;
assert(sourcemap, "Usage: node tools/verify-project.mjs build/sourcemap.json [--baseline]");
const read = name => readFileSync(name);
const json = name => JSON.parse(read(name));
const digest = bytes => createHash("sha256").update(bytes).digest("hex");
const inventory = json("docs/audit/snapshot-hierarchy.json");
assert.equal(digest(read("CityEmpire-StudioSnapshot.rbxl")), inventory.snapshotSha256);

const byPath = new Map();
function visit(node, prefix) {
  const name = prefix + node.name;
  assert(!byPath.has(name), `Duplicate Rojo instance ${name}`);
  byPath.set(name, node);
  for (const child of node.children ?? []) visit(child, name + "/");
}
for (const child of json(sourcemap).children) visit(child, "");
for (const script of inventory.instances.filter(instance => instance.file)) {
  const node = byPath.get(script.path);
  assert.equal(node?.className, script.class, script.path);
  assert(node.filePaths.includes(script.file), script.file);
  if (flags.includes("--baseline")) assert.equal(digest(read(script.file)), script.sourceSha256, script.file);
}

const edges = [];
for (const [instance, node] of byPath) {
  const file = node.filePaths?.find(file => file.endsWith(".luau"));
  if (!file) continue;
  const source = read(file).toString();
  const modulePaths = new Set();
  for (const match of source.matchAll(/\brequire\((?:Shared|ReplicatedStorage:WaitForChild\("Shared"\)|game:GetService\("ReplicatedStorage"\):WaitForChild\("Shared"\)):WaitForChild\("(\w+)"\)\)/g)) {
    modulePaths.add("ReplicatedStorage/Shared/" + match[1]);
  }
  for (const match of source.matchAll(/\brequire\(script\.Parent((?:\.Parent)*):WaitForChild\("(\w+)"\)\)/g)) {
    let parent = posix.dirname(instance);
    for (const _ of match[1].matchAll(/\.Parent/g)) parent = posix.dirname(parent);
    modulePaths.add(parent + "/" + match[2]);
  }
  for (const alias of source.matchAll(/\blocal (\w+) = script\.Parent((?:\.Parent)*):WaitForChild\("(\w+)"\)/g)) {
    let parent = posix.dirname(instance);
    for (const _ of alias[2].matchAll(/\.Parent/g)) parent = posix.dirname(parent);
    const calls = new RegExp(`\\brequire\\(${alias[1]}:WaitForChild\\("(\\w+)"\\)\\)`, "g");
    for (const match of source.matchAll(calls)) modulePaths.add(parent + "/" + alias[3] + "/" + match[1]);
  }
  for (const target of modulePaths) assert.equal(byPath.get(target)?.className, "ModuleScript", `${file} -> ${target}`);
  edges.push([instance, [...modulePaths].sort()]);
}
const remotes = read("src/shared/Remotes.luau").toString();
for (const [section, patterns] of [
  ["Events", /(?:RemoteService:(?:Connect|FireAllClients)\(|RemoteService:FireClient\([^,]+,\s*|Remotes\.GetEvent\()"([\w]+)"/g],
  ["Functions", /(?:RemoteService:SetFunction\(|Remotes\.GetFunction\()"([\w]+)"/g],
]) {
  const list = remotes.match(new RegExp(`Remotes\\.${section} = \\{([\\s\\S]*?)\\n\\}`));
  assert(list, section);
  const names = [...list[1].matchAll(/^\s*"(\w+)",/gm)].map(match => match[1]);
  assert.equal(new Set(names).size, names.length, `Duplicate ${section}`);
  for (const node of byPath.values()) {
    const file = node.filePaths?.find(file => file.endsWith(".luau"));
    if (!file) continue;
    for (const match of read(file).toString().matchAll(patterns)) assert(names.includes(match[1]), `${file}: ${match[1]}`);
  }
}
console.log(JSON.stringify(Object.fromEntries(edges.sort(([a], [b]) => a.localeCompare(b))), null, 2));
