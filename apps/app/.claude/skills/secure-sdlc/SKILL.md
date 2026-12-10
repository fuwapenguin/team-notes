---
name: secure-sdlc
description: Security built into the feature lifecycle - a STRIDE-lite threat model per feature, a secure design checklist, review gates mapped to the security and code-reviewer agents, secrets handling, and pointers to OWASP ASVS (backend, web) and MASVS (mobile). Use when planning or designing a feature that touches auth, data, money, uploads, external input or a new integration. Not for audits of existing code (use the security agent).
metadata:
  verified: "2026-10-10"
  review-every: "180d"
  sources: "https://cheatsheetseries.owasp.org/cheatsheets/Threat_Modeling_Cheat_Sheet.html https://owasp.org/www-project-application-security-verification-standard/ https://github.com/OWASP/ASVS/releases https://github.com/OWASP/ASVS/blob/master/5.0/en/0x03-What-is-the-ASVS.md https://mas.owasp.org/MASVS/ https://github.com/OWASP/masvs/releases https://mas.owasp.org/Profiles/ https://docs.github.com/en/actions/reference/security/secure-use"
---

# Secure SDLC

Security is a property of the design, checked at each step, not a scan at the end. This skill
says what to do at each step and which agent checks it. Keep it light: a feature that touches
nothing sensitive gets a one-line "no new trust boundary" note and moves on.

## When a feature needs a threat model

Write one (template: `references/threat-model-template.md`) when the feature:
- adds or changes authentication, authorization, roles or tenant boundaries;
- stores or moves personal data, special-category, minor or pupil data (paths in
  lib/data/repositories/firebase_functions/**);
- handles money, credits, entitlements or anything with a cost per call (AI, SMS, paid APIs);
- accepts files, deep links, webhooks or other external input;
- adds a third-party service, SDK or a new backend endpoint;
- changes security rules, IAM, CI secrets or what ships in a release build.

Store it at `../../docs/architecture/threat-models/<feature>.md` and link it from the feature
plan. The solution-architect agent owns that folder and writes the threat model.

## Threat model (STRIDE-lite)

The four questions (Threat Modeling Manifesto, via the OWASP cheat sheet):
1. What are we working on? → a small data-flow sketch: actors, app, backend, stores, third
   parties, and the **trust boundaries** between them.
2. What can go wrong? → walk STRIDE over each boundary crossing:

| Letter | Threat | Property broken | Typical question here |
|---|---|---|---|
| S | Spoofing | Authentication | Can a caller pretend to be another user, app or service? |
| T | Tampering | Integrity | Can a client change data, price, role or state it should not? |
| R | Repudiation | Accountability | Can someone deny an action because nothing logged it? |
| I | Information disclosure | Confidentiality | Can data leak via rules, logs, errors, caches, URLs? |
| D | Denial of service | Availability | Can one user exhaust quota, cost or a shared resource? |
| E | Elevation of privilege | Authorization | Can a user reach admin, another tenant or a server-only path? |

3. What are we going to do about it? → per threat: mitigate, eliminate, transfer or accept.
   Accepting a risk is the owner's decision; write down who accepted it and why.
4. Did we do a good enough job? → the review gates below check the mitigations exist and are
   tested.

## Secure design checklist

- **Server decides.** Authorization, prices, roles, quotas and state transitions are enforced on
  the server or in security rules, never only in the client.
- **Deny by default.** New collections, endpoints and buckets start closed; open the minimum.
- **Validate at the boundary.** Every external input (callable payload, webhook, deep link, file,
  query) is validated by schema; reject unknown fields.
- **Least privilege.** Service accounts, API keys and CI tokens get only the roles they need.
- **Secrets never in code or the app bundle.** Server secrets in a secret manager; the client
  holds only public identifiers. Follow the `secrets-and-config` and `secret-rotation` skills
  where installed; the `secret-detector-patterns` skill lists what a leak looks like.
- **Abuse and cost.** Anything that costs money per call has authentication, app attestation where
  available, per-user rate limits and a budget alert.
- **Log for accountability, not for data.** Security-relevant actions are logged with who, what,
  when; logs never hold secrets, tokens or personal data values.
- **Fail closed.** Errors deny access and return a generic message; details go to the logs.
- **Data minimisation.** Collect and keep only what the feature needs; retention is set.
- **Dependencies.** New packages or actions are vetted (`supply-chain`).

## Review gates

| Step | Gate | Who |
|---|---|---|
| Plan | Threat model written when the triggers above apply; mitigations become tasks with tests | feature-planner, solution-architect |
| Sensitive data | Privacy review record exists for changes in lib/data/repositories/firebase_functions/** | /privacy-review (compliance, compliance-drafter) |
| Build | Mitigations implemented with tests (rules tests, negative auth tests) | main session, testing |
| Review | Diff review for correctness and security smells | code-reviewer, then security for the trigger areas |
| CI | Secret scan, dependency advisories, pinned actions | `ci-security-controls` |
| Release | No open high or critical security finding; risk acceptances signed | launch-gate |

The security agent is read-only and reports; the main session fixes; launch-gate decides.

## Requirements catalogues (pointers)

Use these to pick requirements for a feature or an audit, not to copy them wholesale.

- **OWASP ASVS** (web apps, APIs, backends): latest stable version **5.0.0**. Three levels: L1 is the
  minimum starting point (~20% of requirements), L2 is what most applications should aim for, L3 is
  for the highest assurance. Cite requirements with the version, e.g. `v5.0.0-1.2.5`, because ids
  change between versions.
- **OWASP MASVS** (mobile apps): latest release **v2.1.0**, groups STORAGE, CRYPTO, AUTH, NETWORK,
  PLATFORM, CODE, RESILIENCE, PRIVACY. Testing profiles MAS-L1, MAS-L2, MAS-R, MAS-P. Flutter
  how-to per group: `mobile-security-masvs` skill.

## Report (when this skill drove a design review)

- Threat model path, or "not needed: <reason>".
- Threats with response (mitigate / eliminate / transfer / accept) and the task or test for each.
- Risk acceptances with who decided.
- Gates not yet passed. What was not checked.
