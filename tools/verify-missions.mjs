import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const read = file => readFileSync("src/" + file, "utf8");
const shared = name => read("shared/" + name + ".luau");
const service = name => read("server/Services/" + name + ".luau");
const ids = source => [...source.matchAll(/\bId = "(\w+)"/g)].map(match => match[1]);
const keys = source => [...source.matchAll(/^\t(\w+) = \{/gm)].map(match => match[1]);
const definitions = shared("MissionData");
const orderText = definitions.match(/MissionData\.Order = \{([\s\S]+?)\n\}/)[1];
const order = [...orderText.matchAll(/"(\w+)"/g)].map(match => match[1]);
assert.equal(order.length, new Set(order).size, "Duplicate mission in order");

const missions = new Map();
for (const [, id, body] of definitions.matchAll(/^\t(\w+) = \{\n(\s*Title = [\s\S]*?)(?=^\t\w+ = \{\n\s*Title =|^return MissionData)/gm)) {
  assert(!missions.has(id), `Duplicate mission definition ${id}`);
  missions.set(id, body);
}
assert.equal(missions.size, order.length, "Mission order and definition count differ");
const events = new Set();
for (const file of readdirSync("src/server/Services").filter(file => file.endsWith(".luau"))) {
  const source = read("server/Services/" + file);
  for (const [, event] of source.matchAll(/GameEvents\.Fire\(\w+,\s*"(\w+)"(?=\s*[,\)])/g)) events.add(event);
}
for (const [file, expression, names] of [
  ["BusinessService", /GameEvents\.Fire\(player, "Serve_" \.\. business.Id/, ids(shared("BusinessData")).map(id => "Serve_" + id)],
  ["RaceService", /GameEvents\.Fire\(player, "Race_" \.\. race.Id/, ids(shared("RaceData")).map(id => "Race_" + id)],
  ["InteriorService", /GameEvents\.Fire\(player, "Enter_" \.\. typeName/, keys(shared("InteriorData")).map(id => "Enter_" + id)],
  ["HustleService", /GameEvents\.Fire\(player, "Hustle_" \.\. itemId/, keys(shared("HustleData")).map(id => "Hustle_" + id)],
]) {
  assert.match(service(file), expression);
  for (const name of names) events.add(name);
}
const country = service("CountryService");
assert.match(country, /GameEvents\.Fire\(player, zone.Event/);
assert.match(country, /GameEvents\.Fire\(player, eventName/);
for (const [, name] of country.matchAll(/addZone\([^\n]+, "(\w+)",/g)) events.add(name);
for (const [, list] of country.matchAll(/Events = \{([^}]+)\}/g)) {
  for (const [, name] of list.matchAll(/"(\w+)"/g)) events.add(name);
}
for (const [, name] of country.matchAll(/stashPrompt\([^\n]+, "(\w+)"\)/g)) events.add(name);
const landmark = service("LandmarkService");
assert.match(landmark, /GameEvents\.Fire\(rider, eventName/);
for (const [, name] of landmark.matchAll(/rideSeat\([^\n]+, "(\w+)",/g)) events.add(name);

const assets = new Set([
  "Workers", "Managers", "Upgrades", "Businesses", "Franchises", "Vehicles", "Weapons", "Homes",
  "BiggerHome", "Properties", "PropertyUpgrades", "BusinessUpgrades", "BusinessStages", "BurgerUpgrades",
  "ArcadeUpgrades", "Furniture", "ActiveFurniture", "ActiveDecor", "CareerShifts",
  ...[...shared("PropertyData").matchAll(/District = "([^"]+)"/g)].map(match => "Property:" + match[1]),
]);
const npcs = new Set(keys(shared("NPCData")));
const prerequisite = new Map();
for (const id of order) {
  const body = missions.get(id);
  assert(body, `Missing mission ${id}`);
  const giver = body.match(/\bGiver = "(\w+)"/)?.[1];
  assert(npcs.has(giver), `${id}: unknown giver ${giver}`);
  const level = Number(body.match(/\bRequiredLevel = (\d+),/)?.[1]);
  assert(level >= 1 && level <= 100, `${id}: invalid level`);
  const reward = body.match(/Reward = \{ Cash = (\d+), XP = (\d+) \}/);
  assert(reward && Number(reward[1]) > 0 && Number(reward[2]) > 0, `${id}: invalid reward`);
  const required = body.match(/\bRequires = "(\w+)"/)?.[1];
  if (required) prerequisite.set(id, required);
  const stepsText = body.slice(body.indexOf("Steps = {"), reward.index);
  const steps = [...stepsText.matchAll(/\{\s*Type = "(\w+)"([\s\S]*?)(?=\{\s*Type =|$)/g)];
  assert(steps.length > 0, `${id}: missing steps`);
  for (const [, type, argumentsText] of steps) {
    const value = name => argumentsText.match(new RegExp(`\\b${name} = "([^"]+)"`))?.[1];
    assert(value("Text"), `${id}: missing objective text`);
    const count = argumentsText.match(/\bCount = ([^,}]+)/)?.[1];
    if (count) assert(/^\d+$/.test(count) && Number(count) > 0, `${id}: invalid count`);
    switch (type) {
      case "GoTo": assert.match(argumentsText, /\bPosition = /); break;
      case "TalkTo": assert(npcs.has(value("Npc")), `${id}: unknown NPC ${value("Npc")}`); break;
      case "Collect": assert(["Package", "Scrap"].includes(value("Item"))); assert.match(argumentsText, /\bPositions = /); break;
      case "Have": assert(assets.has(value("Have")), `${id}: unknown ownership objective ${value("Have")}`); break;
      case "Event": assert(events.has(value("Event")), `${id}: missing producer for ${value("Event")}`); break;
      default: assert.fail(`${id}: unknown step type ${type}`);
    }
  }
}
for (const id of order) {
  const visited = new Set();
  for (let current = id; current; current = prerequisite.get(current)) {
    assert(missions.has(current), `${id}: unknown prerequisite ${current}`);
    assert(!visited.has(current), `${id}: prerequisite cycle through ${current}`);
    visited.add(current);
  }
}

console.log(`Verified ${missions.size} mission IDs, prerequisites, NPC references, reward values and objective producers.`);
