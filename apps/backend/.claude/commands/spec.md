---
description: Kick off a structured feature spec for Team Notes — injects the project's regression buckets, tenancy and secret-handling constraints before drafting requirements / acceptance / tests.
argument-hint: "<feature one-liner>"
allowed-tools: Read, Grep, Glob, Skill, Agent
---

# /spec

Start spec-driven work on a new feature. The spec must land with the project's invariants baked in, not bolted on afterward. Do NOT delegate the spec to a subagent: walk the constraint inject, then draft inline.

## Step 1 — Restate the feature

The user's one-liner: `$ARGUMENTS`. If empty, ask for it (one short question, no preamble).

## Step 2 — Identify affected areas

List every subproject / layer that ships code for this feature (within functions/src/). Pure infrastructure goes through the project's infra skill. For each affected area, point at its source-of-truth doc (its `CLAUDE.md`, or the workspace context doc where it has none) and read it.

## Step 3 — Inject constraints

Apply every block that matches; skip the rest. Cite the constraint by the ID the project uses (from the `security` and `bug-hunter` agents' risk catalogues or the matching skill).

### All areas
- Project risk areas: multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Name which ones the feature touches.
- Regression-sensitive files: if the feature touches any path a skill lists as regression-sensitive, the spec **must** name the regression buckets it could hit (from the `bug-hunter` agent), and the test plan names the test that would catch each.
- Tenancy: every new query or write is scoped to the owning user / tenant. The test plan includes a tenancy assertion test (a second user cannot read or modify the first user's data).
- Secrets: never logged; any output path that can carry secrets or personal data goes through the existing masking / filter chain — no new path may bypass it.
- Auth runs before any handler or connection upgrade.

### Backend functions
- Every new callable / handler validates its payload with a schema, checks auth and App Check, and pins the region.
- Secrets via the platform secret manager, never `process.env` literals.

### Cross-cutting / infra
- Touching K8s, Helm or deployment config: cite the infra conventions skill.
- Touching a wire protocol or public API contract: cite its protocol skill and state backward compatibility.
- A feature spanning several areas lists every applicable block, in the order the feature touches them.

## Step 4 — Draft the spec

Produce these sections in order. Tight, no fluff, no emojis.

```
# Spec: <feature title>

## Goal
<1-2 sentences, user outcome>

## Affected areas
- <area>: <which surface>

## Constraints honored
- <ID — constraint, e.g. tenancy: every new query scoped by user id>

## Requirements
- R1 ...

## Acceptance criteria
- AC1 ...

## Edge cases
- <flaky network, races, empty / huge inputs, locale (en, nl), etc.>

## Test plan
- <unit / widget / integration / golden, by file>
- <regression test per at-risk bucket>
- <tenancy assertion test where data is scoped>

## Rollout plan
- <feature flag? staged?>
- <metrics to watch>
- <rollback path>
```

## Step 5 — Cross-link

After the draft, suggest:
- `feature-planner` to turn the spec into an implementation plan.
- `/review-diff` once implementation lands, to catch convention drift early.
- `/audit-change` if the feature touches auth, tokens, sessions, WebSockets, infrastructure or secret handling.
- The project's testing-pattern skills for test scaffolding.
- The project's tracker workflow skill if the feature should land as an issue.

## Constraints

- Read-only on source code unless the user opens a follow-up edit task.
- Don't draft the implementation here. The spec is the contract.
