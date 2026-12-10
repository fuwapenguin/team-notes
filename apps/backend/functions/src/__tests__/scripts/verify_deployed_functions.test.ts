import {describe, expect, it} from "vitest";
import {exportedFunctions, listedFunctions, missingFunctions} from "../../../scripts/verify_deployed_functions.mjs";

const fn = (regions?: string[]) => Object.assign(() => undefined, {__endpoint: regions ? {region: regions} : {}});

describe("verify_deployed_functions", () => {
  it("picks only Firebase function exports, sorted by name", () => {
    const exported = exportedFunctions({zeta: fn(["europe-west4"]), alpha: fn(["europe-west4"]), RETENTION_DAYS: 365, helper: () => undefined});
    expect(exported).toEqual([
      {name: "alpha", regions: ["europe-west4"]},
      {name: "zeta", regions: ["europe-west4"]},
    ]);
  });

  it("reads the ids and regions from functions:list --json", () => {
    const json = JSON.stringify({status: "success", result: [{id: "addMember", region: "europe-west4", platform: "gcfv2"}]});
    expect(listedFunctions(json)).toEqual([{name: "addMember", region: "europe-west4"}]);
  });

  it("an empty project lists nothing", () => {
    expect(listedFunctions(JSON.stringify({status: "success", result: []}))).toEqual([]);
  });

  it("refuses a failed or non-JSON listing", () => {
    expect(() => listedFunctions(JSON.stringify({status: "error", error: "Permission denied"}))).toThrow("Permission denied");
    expect(() => listedFunctions("not json")).toThrow("not JSON");
  });

  it("reports nothing when every export is deployed in its region", () => {
    const exported = [{name: "addMember", regions: ["europe-west4"]}];
    expect(missingFunctions(exported, [{name: "addMember", region: "europe-west4"}])).toEqual([]);
  });

  it("names a function that is missing or deployed only in another region", () => {
    const exported = [
      {name: "addMember", regions: ["europe-west4"]},
      {name: "removeMember", regions: ["europe-west4"]},
      {name: "exportMyData", regions: []},
    ];
    const listed = [{name: "addMember", region: "us-central1"}];
    expect(missingFunctions(exported, listed)).toEqual(["addMember (europe-west4)", "removeMember (europe-west4)", "exportMyData"]);
  });
});
