import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { zstdDecompressSync } from "node:zlib";

// Read-only decoder for version-zero Roblox binary files with Zstandard chunks.
const originalHash = "a45c331669b6dc6e055b095f4ff65b237aa0869b5849f790a279c65da0e86ae9";
const [input, output, expectedHash = originalHash, ...extra] = process.argv.slice(2);
assert(input && output && !extra.length && /^[a-f0-9]{64}$/i.test(expectedHash),
  "Usage: node tools/extract-snapshot.mjs SNAPSHOT.rbxl NEW_DIRECTORY [EXPECTED_SHA256]");
const bytes = readFileSync(input);
const sha256 = data => createHash("sha256").update(data).digest("hex");
assert.equal(sha256(bytes), expectedHash.toLowerCase());
assert.equal(bytes.subarray(0, 16).toString("hex"), "3c726f626c6f782189ff0d0a1a0a0000");

function readString(data, offset) {
  const end = offset + 4 + data.readUInt32LE(offset);
  assert(end <= data.length);
  return [data.subarray(offset + 4, end), end];
}

function readRefs(data, offset, count) {
  assert(offset + count * 4 <= data.length);
  let id = 0;
  return Array.from({ length: count }, (_, i) => {
    const code = (data[offset + i] << 24 | data[offset + count + i] << 16
      | data[offset + 2 * count + i] << 8 | data[offset + 3 * count + i]) >>> 0;
    id += (code >>> 1) ^ -(code & 1);
    return id;
  });
}

const classes = new Map();
const instances = new Map();
const counts = {};
let parentData;
let sawEnd = false;
for (let offset = 32; offset < bytes.length;) {
  const tag = bytes.toString("latin1", offset, offset + 4);
  const compressed = bytes.readUInt32LE(offset + 4);
  const size = bytes.readUInt32LE(offset + 8);
  const end = offset + 16 + (compressed || size);
  assert(end <= bytes.length);
  const payload = bytes.subarray(offset + 16, end);
  offset = end;
  const data = compressed ? zstdDecompressSync(payload) : payload;
  assert.equal(data.length, size);
  counts[tag] = (counts[tag] ?? 0) + 1;

  if (tag === "INST") {
    const [name, next] = readString(data, 4);
    const count = data.readUInt32LE(next + 1);
    const ids = readRefs(data, next + 5, count);
    const properties = [];
    classes.set(data.readUInt32LE(0), { ids, properties });
    for (const id of ids) {
      assert(!instances.has(id));
      instances.set(id, { id, class: name.toString(), properties });
    }
  } else if (tag === "PROP") {
    const [nameBytes, next] = readString(data, 4);
    const name = nameBytes.toString();
    const type = data[next];
    const { ids, properties } = classes.get(data.readUInt32LE(0));
    properties.push(name);
    let cursor = next + 1;
    for (const [i, id] of ids.entries()) {
      const instance = instances.get(id);
      if (name === "Name" || name === "Source") {
        assert.equal(type, 1);
        const [value, endOfString] = readString(data, cursor);
        instance[name === "Name" ? "name" : "source"] = name === "Name" ? value.toString() : value;
        cursor = endOfString;
      } else if (name === "Disabled") {
        assert.equal(type, 2);
        instance.disabled = Boolean(data[cursor + i]);
      } else if (name === "RunContext") {
        assert.equal(type, 0x12);
        instance.runContext = (data[cursor + i] << 24 | data[cursor + ids.length + i] << 16
          | data[cursor + 2 * ids.length + i] << 8 | data[cursor + 3 * ids.length + i]) >>> 0;
      }
    }
  } else if (tag === "PRNT") {
    assert(!parentData);
    parentData = data;
  } else if (tag === "END\0") {
    assert.equal(data.toString(), "</roblox>");
    assert.equal(end, bytes.length);
    sawEnd = true;
  } else {
    assert(["SSTR", "META"].includes(tag), `Unsupported chunk ${tag}`);
  }
}
assert(sawEnd && parentData);
assert.equal(classes.size, bytes.readUInt32LE(16));
assert.equal(instances.size, bytes.readUInt32LE(20));
const parentCount = parentData.readUInt32LE(1);
assert.equal(parentCount, instances.size);
const children = readRefs(parentData, 5, parentCount);
const parents = readRefs(parentData, 5 + 4 * parentCount, parentCount);
for (const [i, id] of children.entries()) {
  const instance = instances.get(id);
  assert.equal(instance.parent, undefined);
  instance.parent = parents[i];
}
function instancePath(instance, visited = new Set()) {
  assert(!visited.has(instance.id));
  assert.equal(typeof instance.name, "string");
  visited.add(instance.id);
  if (instance.parent === -1) return instance.name;
  return instancePath(instances.get(instance.parent), visited) + "/" + instance.name;
}

const roots = [
  ["ServerScriptService/", "src/server/"],
  ["StarterPlayer/StarterPlayerScripts/", "src/client/"],
  ["ReplicatedStorage/Shared/", "src/shared/"],
];
const suffixes = { Script: ".server.luau", LocalScript: ".client.luau", ModuleScript: ".luau" };
const outputPaths = new Set();
mkdirSync(output);
const inventory = [...instances.values()].sort((a, b) => a.id - b.id).map(instance => {
  const { source, ...entry } = instance;
  entry.path = instancePath(instance);
  if (suffixes[instance.class]) {
    assert(Buffer.isBuffer(source));
    const root = roots.find(([prefix]) => entry.path.startsWith(prefix));
    const relative = root && entry.path.slice(root[0].length);
    const mapped = relative && /^[\w]+(?:\/[\w]+)*$/.test(relative)
      ? root[1] + relative + suffixes[instance.class] : null;
    entry.file = mapped && !outputPaths.has(mapped.toLowerCase()) ? mapped
      : `unmapped/${entry.id}${suffixes[instance.class]}`;
    outputPaths.add(entry.file.toLowerCase());
    entry.sourceSha256 = sha256(source);
    entry.sourceBytes = source.length;
    const destination = resolve(output, entry.file);
    mkdirSync(dirname(destination), { recursive: true });
    writeFileSync(destination, source, { flag: "wx" });
  } else {
    assert.equal(source, undefined);
  }
  return entry;
});
writeFileSync(resolve(output, "snapshot-hierarchy.json"), JSON.stringify({
  snapshotSha256: sha256(bytes),
  chunks: counts,
  propertyNamesByClass: Object.fromEntries(inventory.map(instance => [instance.class, instance.properties])),
  instances: inventory.map(({ properties, ...instance }) => instance),
}, null, 2) + "\n", { flag: "wx" });
