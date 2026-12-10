# 0002: No always-on instances
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform

**In short:** No function keeps a warm copy running; cold starts are fixed in code (small imports, lazy loading), not by paying for idle machines.

## Decision
Never set `minInstances`. Every function sets `maxInstances` to cap cost.

## Consequences
- The first call after idle is slower; `index.ts` exports keep each function's import graph small.
