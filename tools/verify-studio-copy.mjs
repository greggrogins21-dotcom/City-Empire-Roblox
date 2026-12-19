import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { zstdDecompressSync } from "node:zlib";

const [archive, copy, beforeManifest, afterManifest, sourcemap] = process.argv.slice(2);
assert(sourcemap, "Usage: node tools/verify-studio-copy.mjs ARCHIVE.rbxl COPY.rbxl BEFORE.json AFTER.json SOURCEMAP.json");
const hash = bytes => createHash("sha256").update(bytes).digest("hex");
const before = JSON.parse(readFileSync(beforeManifest));
const after = JSON.parse(readFileSync(afterManifest));
const originalBytes = readFileSync(archive);
const copyBytes = readFileSync(copy);
assert.equal(hash(originalBytes), before.snapshotSha256);
assert.equal(hash(copyBytes), after.snapshotSha256);
const byId = new Map(after.instances.map(item => [item.id, item]));
const byPath = new Map(after.instances.filter(item => item.file).map(item => [item.path, item]));

for (const old of before.instances) {
  const actual = byId.get(old.id);
  for (const key of ["class", "name", "parent", "disabled", "runContext"]) {
    assert.equal(actual?.[key], old[key], `${old.path}: ${key}`);
  }
}

function preservedChunks(file) {
  const chunks = new Map();
  for (let at = 32; at < file.length;) {
    const tag = file.toString("latin1", at, at + 4);
    const compressed = file.readUInt32LE(at + 4);
    const size = file.readUInt32LE(at + 8);
    const next = at + 16 + (compressed || size);
    assert(next <= file.length);
    let preserve = tag !== "PRNT";
    if (tag === "PROP") {
      const payload = file.subarray(at + 16, next);
      const data = compressed ? zstdDecompressSync(payload) : payload;
      preserve = data.toString("utf8", 8, 8 + data.readUInt32LE(4)) !== "Source";
    }
    if (preserve) {
      const key = hash(file.subarray(at, next));
      chunks.set(key, (chunks.get(key) ?? 0) + 1);
    }
    at = next;
  }
  return chunks;
}
const actualChunks = preservedChunks(copyBytes);
for (const [key, count] of preservedChunks(originalBytes)) {
  assert((actualChunks.get(key) ?? 0) >= count, `Missing untouched chunk ${key}`);
}
const visited = new Set();
function visit(node, parent) {
  const path = parent ? `${parent}/${node.name}` : node.name;
  const source = node.filePaths?.find(file => file.endsWith(".luau"));
  if (source) {
    assert.equal(byPath.get(path)?.class, node.className, path);
    assert.equal(byPath.get(path)?.sourceSha256, hash(readFileSync(source)), path);
    visited.add(path);
  }
  for (const child of node.children ?? []) visit(child, path);
}
for (const node of JSON.parse(readFileSync(sourcemap)).children) visit(node, "");
assert.equal(byPath.size, visited.size, "Unexpected script in assembled place");
console.log(`Verified ${before.instances.length} preserved instances and ${visited.size} exact script mappings.`);
