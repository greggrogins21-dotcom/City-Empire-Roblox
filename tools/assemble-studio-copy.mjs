import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { zstdDecompressSync } from "node:zlib";

const [archive, inventoryPath, sourcemapPath, output] = process.argv.slice(2);
assert(archive && inventoryPath && sourcemapPath && output,
  "Usage: node tools/assemble-studio-copy.mjs ARCHIVE.rbxl INVENTORY.json SOURCEMAP.json NEW_COPY.rbxl");
const bytes = readFileSync(archive);
const inventory = JSON.parse(readFileSync(inventoryPath));
assert.equal(createHash("sha256").update(bytes).digest("hex"), inventory.snapshotSha256);
assert.equal(bytes.subarray(0, 16).toString("hex"), "3c726f626c6f782189ff0d0a1a0a0000");

const classes = new Set(["Folder", "ModuleScript", "Script", "LocalScript"]);
const mapped = new Map();
function visit(node, parent) {
  const path = parent + "/" + node.name;
  assert(!mapped.has(path), `Duplicate source mapping for ${path}`);
  mapped.set(path, node);
  for (const child of node.children ?? []) visit(child, path);
}
for (const child of JSON.parse(readFileSync(sourcemapPath)).children) visit(child, "");

const byPath = new Map();
for (const instance of inventory.instances) {
  const path = "/" + instance.path;
  const list = byPath.get(path) ?? [];
  list.push(instance);
  byPath.set(path, list);
}
const additions = new Map();
const sourceUpdates = new Map();
const seenScripts = new Set();
let nextId = Math.max(...inventory.instances.map(instance => instance.id)) + 1;
for (const [path, node] of mapped) {
  const possible = byPath.get(path) ?? [];
  const source = (node.filePaths ?? []).find(file => file.endsWith(".luau"));
  assert(possible.length <= 1, `Ambiguous Studio path ${path}`);
  const existing = possible[0];
  if (source) seenScripts.add(path);
  if (existing) {
    assert.equal(existing.class, node.className, path);
    if (source) sourceUpdates.set(existing.id, readFileSync(source));
  } else {
    assert(classes.has(node.className), `Cannot add ${node.className} at ${path}`);
    const parent = path.slice(0, path.lastIndexOf("/"));
    const parentId = additions.get(parent)?.id ?? byPath.get(parent)?.[0]?.id;
    assert(parentId !== undefined, `Missing Studio parent for ${path}`);
    additions.set(path, { id: nextId++, parentId, node, source: source ? readFileSync(source) : null });
  }
}
for (const instance of inventory.instances) {
  if (instance.file) assert(seenScripts.has("/" + instance.path), `Unreconciled Studio script ${instance.path}`);
}

function u32(value) {
  const buffer = Buffer.alloc(4);
  buffer.writeUInt32LE(value);
  return buffer;
}
function str(value) {
  const buffer = Buffer.isBuffer(value) ? value : Buffer.from(value);
  return Buffer.concat([u32(buffer.length), buffer]);
}
function refs(data, offset, count) {
  let value = 0;
  return Array.from({ length: count }, (_, i) => {
    const word = data[offset + i] << 24 | data[offset + count + i] << 16
      | data[offset + 2 * count + i] << 8 | data[offset + 3 * count + i];
    return value += (word >>> 1) ^ -(word & 1);
  });
}
function encodeRefs(values) {
  let previous = 0;
  const bytes = Buffer.alloc(4 * values.length);
  for (const [i, value] of values.entries()) {
    const delta = value - previous;
    const zigzag = (delta << 1) ^ (delta >> 31);
    previous = value;
    for (let plane = 0; plane < 4; plane++) bytes[plane * values.length + i] = zigzag >>> (24 - 8 * plane);
  }
  return bytes;
}
function chunk(tag, payload) {
  return Buffer.concat([Buffer.from(tag, "latin1"), u32(0), u32(payload.length), u32(0), payload]);
}
function stringProperty(classId, name, values) {
  return chunk("PROP", Buffer.concat([u32(classId), str(name), Buffer.from([1]), ...values.map(str)]));
}

const header = Buffer.from(bytes.subarray(0, 32));
const result = [header];
const classMembers = new Map();
const updated = new Set();
let addedClasses = 0;
let appendedParents = false;
for (let offset = 32; offset < bytes.length;) {
  const first = offset;
  const tag = bytes.toString("latin1", offset, offset + 4);
  const compressed = bytes.readUInt32LE(offset + 4);
  const size = bytes.readUInt32LE(offset + 8);
  const payload = bytes.subarray(offset + 16, offset + 16 + (compressed || size));
  offset += 16 + (compressed || size);
  assert(offset <= bytes.length);
  if (!["INST", "PROP", "PRNT"].includes(tag)) {
    result.push(bytes.subarray(first, offset));
    continue;
  }
  const data = compressed ? zstdDecompressSync(payload) : payload;
  assert.equal(data.length, size);
  const classId = data.readUInt32LE(0);
  const nameLength = data.readUInt32LE(4);
  if (tag === "INST") {
    const cursor = 8 + nameLength + 1;
    classMembers.set(classId, refs(data, cursor + 4, data.readUInt32LE(cursor)));
  } else if (tag === "PROP" && data.toString("utf8", 8, 8 + nameLength) === "Source") {
    const ids = classMembers.get(classId);
    let cursor = 8 + nameLength;
    assert.equal(data[cursor++], 1);
    const replacement = ids.map(id => {
      const length = data.readUInt32LE(cursor);
      const original = data.subarray(cursor + 4, cursor + 4 + length);
      cursor += length + 4;
      if (sourceUpdates.has(id)) updated.add(id);
      return sourceUpdates.get(id) ?? original;
    });
    result.push(stringProperty(classId, "Source", replacement));
    continue;
  } else if (tag === "PRNT") {
    assert(!appendedParents && data[0] === 0);
    appendedParents = true;
    const count = data.readUInt32LE(1);
    const children = refs(data, 5, count);
    const parents = refs(data, 5 + count * 4, count);
    let newClassId = Math.max(...classMembers.keys()) + 1;
    const groups = Map.groupBy(additions.values(), item => item.node.className);
    for (const [className, items] of groups) {
      const ids = items.map(item => item.id);
      result.push(chunk("INST", Buffer.concat([
        u32(newClassId), str(className), Buffer.from([0]), u32(ids.length), encodeRefs(ids),
      ])));
      result.push(stringProperty(newClassId, "Name", items.map(item => item.node.name)));
      if (className !== "Folder") {
        assert(items.every(item => item.source));
        result.push(stringProperty(newClassId, "Source", items.map(item => item.source)));
      }
      addedClasses++;
      newClassId++;
    }
    for (const item of additions.values()) {
      children.push(item.id);
      parents.push(item.parentId);
    }
    result.push(chunk("PRNT", Buffer.concat([
      Buffer.from([0]), u32(children.length), encodeRefs(children), encodeRefs(parents),
    ])));
    continue;
  }
  result.push(bytes.subarray(first, offset));
}
assert(appendedParents);
assert.equal(updated.size, sourceUpdates.size, "Every source must have been updated");
header.writeUInt32LE(header.readUInt32LE(16) + addedClasses, 16);
header.writeUInt32LE(header.readUInt32LE(20) + additions.size, 20);
writeFileSync(output, Buffer.concat(result), { flag: "wx" });
console.log(`Wrote ${output}. Replaced ${updated.size} script sources and added ${additions.size} source-managed instances.`);
