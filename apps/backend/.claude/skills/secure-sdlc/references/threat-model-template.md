---
metadata:
  verified: "2026-10-10"
  review-every: "180d"
  sources: "https://cheatsheetseries.owasp.org/cheatsheets/Threat_Modeling_Cheat_Sheet.html"
---

# Threat model: <feature>

> Date: <YYYY-MM-DD> · Author: <who> · Plan: <link> · Status: draft | reviewed
> Reviewed by: <agent or person> · Risk acceptances signed by: The owner

## 1. What are we working on?

One paragraph: what the feature does, for whom, which data.

Data-flow sketch (text is fine):
```
[User device: app] --(HTTPS, auth token)--> [Backend endpoint] --> [Database: <collection>]
                                               |
                                               +--> [Third party: <name>] (what data)
```

| Element | Type (actor / process / store / third party) | Data it holds or sees | Classification |
|---|---|---|---|
| | | | public / personal / special-category / minor / pupil |

Trust boundaries crossed (each arrow that goes from less trusted to more trusted, or leaves your
control):
1. Device → backend
2. Backend → third party
3. ...

## 2. What can go wrong? (STRIDE per boundary)

| # | Boundary | S/T/R/I/D/E | Threat (one line) | Likelihood (L/M/H) | Impact (L/M/H) |
|---|---|---|---|---|---|
| 1 | Device → backend | S | Caller reuses another user's id in the payload | M | H |
| 2 | | | | | |

Prompts per letter:
- **S** Who is the caller, really? Token checked server-side? Service-to-service identity?
- **T** Which fields can the client write? Are price, role, owner, status server-set?
- **R** Is the action logged with actor and time? Can logs be altered by the actor?
- **I** Rules, error messages, logs, analytics events, URLs, caches, backups, exports.
- **D** Unbounded queries, fan-out, large uploads, paid calls per request, retries.
- **E** Admin paths, cross-tenant reads, custom claims, debug flags left on.

## 3. What are we going to do about it?

| # | Response (mitigate / eliminate / transfer / accept) | Control | Task | Test that proves it |
|---|---|---|---|---|
| 1 | mitigate | Server reads uid from the token, ignores payload uid | <task> | negative test: other uid → permission denied |

Accepted risks (each needs the owner's name and a reason):
| # | Why accepted | Residual risk | Accepted by | Date | Review date |
|---|---|---|---|---|---|

## 4. Did we do a good enough job?

- [ ] Data-flow sketch matches the code that was built
- [ ] Every threat has a response
- [ ] Every mitigation has a test or a review check
- [ ] Privacy review record exists if sensitive data is involved
- [ ] Open items carried into the plan or tracker
