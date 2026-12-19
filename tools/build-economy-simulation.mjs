import { mkdirSync, readFileSync, writeFileSync } from "node:fs";

const moduleFiles = [
  "Config", "NPCData", "TownData", "BusinessData", "TycoonData", "CareerData", "VehicleData",
  "PropertyData", "HomeData",
];
const template = moduleFiles.map(name =>
  `sources.${name} = function()\n${readFileSync(`src/shared/${name}.luau`, "utf8")}\nend`
).join("\n");
const helper = readFileSync("src/server/Infrastructure/CareerProgress.luau", "utf8");
const runner = readFileSync("tools/economy-simulation.luau", "utf8");
mkdirSync("build", { recursive: true });
writeFileSync("build/economy-simulation.luau", `local sources = {}\n${template}\nsources.CareerProgress = function()\n${helper}\nend\n${runner}`);
