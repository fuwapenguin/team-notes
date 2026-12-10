// Checks that every function the built code exports is deployed in the target project.
//
// Usage, from apps/backend/functions after `npm run build`:
//   node scripts/verify_deployed_functions.mjs --list                 prints the exported functions
//   node scripts/verify_deployed_functions.mjs <functions-list.json>  compares with `firebase functions:list --json`

import {readFileSync} from "node:fs";
import {createRequire} from "node:module";
import {dirname, join} from "node:path";
import {fileURLToPath} from "node:url";

const FUNCTIONS_ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");

/** Firebase marks every function export with `__endpoint`; that is also how the CLI discovers them. */
export function exportedFunctions(module) {
  return Object.entries(module)
    .filter(([, value]) => value !== null && typeof value === "function" && typeof value.__endpoint === "object")
    .map(([name, value]) => ({name, regions: value.__endpoint.region ?? []}))
    .sort((a, b) => a.name.localeCompare(b.name));
}

export function listedFunctions(jsonText) {
  let parsed;
  try {
    parsed = JSON.parse(jsonText);
  } catch {
    throw new Error("functions:list output is not JSON.");
  }
  if (parsed?.status !== "success" || !Array.isArray(parsed.result)) {
    throw new Error(`functions:list did not succeed: ${parsed?.error ?? JSON.stringify(parsed).slice(0, 200)}`);
  }
  return parsed.result.map((endpoint) => ({name: endpoint.id, region: endpoint.region}));
}

export function missingFunctions(exported, listed) {
  const deployed = new Set(listed.map(({name, region}) => `${name}@${region}`));
  const listedNames = new Set(listed.map(({name}) => name));
  return exported
    .filter(({name, regions}) => (regions.length === 0 ? !listedNames.has(name) : regions.some((region) => !deployed.has(`${name}@${region}`))))
    .map(({name, regions}) => (regions.length === 0 ? name : `${name} (${regions.join(", ")})`));
}

function loadBuiltFunctions() {
  const require = createRequire(import.meta.url);
  return exportedFunctions(require(join(FUNCTIONS_ROOT, "lib", "index.js")));
}

function main(args) {
  const exported = loadBuiltFunctions();
  if (exported.length === 0) {
    console.error("No functions found in lib/index.js. Run `npm run build` first.");
    return 1;
  }
  if (args[0] === "--list") {
    for (const {name, regions} of exported) console.log(`${name} ${regions.join(",")}`);
    console.log(`${exported.length} exported functions.`);
    return 0;
  }
  if (!args[0]) {
    console.error("Pass the path of the `firebase functions:list --json` output, or --list.");
    return 1;
  }
  const missing = missingFunctions(exported, listedFunctions(readFileSync(args[0], "utf8")));
  if (missing.length > 0) {
    console.error(`::error::${missing.length} of ${exported.length} exported functions are not deployed: ${missing.join(", ")}`);
    return 1;
  }
  console.log(`All ${exported.length} exported functions are deployed.`);
  return 0;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (error) {
    console.error(`::error::${error instanceof Error ? error.message : String(error)}`);
    process.exitCode = 1;
  }
}
