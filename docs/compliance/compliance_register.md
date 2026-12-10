# Compliance register

The one list of legal and regulatory obligations for this template. Compliance never blocks development or deployment: Claude and the `compliance-drafter` agent *prepare* the documents and record them here as `NEEDS-LEGAL-REVIEW`; whoever is responsible for privacy in a real product verifies and clears them before a production launch.

> **Non-blocking.** Nothing in this file gates a feature, build, merge or deploy. The pre-push hook prints open items (`compliance-register-warn`) but never stops the push.

## How it works
1. A change touches personal data, consent, a new sub-processor, retention, deletion, security rules or logging → the `compliance-drafter` agent writes the draft under `docs/compliance/**` and adds or updates a row here.
2. The read-only `compliance` agent checks the drafts against current law.
3. The responsible person reviews the draft and sets the status.

## Status values
| Status | Meaning |
|---|---|
| `NOT-STARTED` | Obligation identified, no draft yet. |
| `DRAFTED` | Draft written, not yet checked by the `compliance` agent. |
| `NEEDS-LEGAL-REVIEW` | Draft ready for legal review. |
| `LEGAL-APPROVED` | Reviewed and filed; sign-off quoted in the linked doc. |
| `DEFERRED` | Consciously deferred, with a recorded reason. |
| `N-A` | Not applicable, with a recorded reason. |

## Register
| ID | Obligation | Area | Law / articles | Draft | Status | Updated |
|---|---|---|---|---|---|---|
| COMP-001 | Record of processing for the sample app | all data | GDPR Art. 30 | `docs/architecture/data/data-flows.md` | DRAFTED | 2026-12-09 |
| COMP-002 | Right of access and portability (export) | account | GDPR Art. 15, 20 | callable `exportMyData`, `data-model.md` | DRAFTED | 2026-12-09 |
| COMP-003 | Right to erasure (account deletion, anonymised shared notes) | account | GDPR Art. 17 | ADR 0006, `retention.md` | DRAFTED | 2026-12-09 |
| COMP-004 | Storage limitation for the audit log (365 days) | audit | GDPR Art. 5(1)(e) | `retention.md` | DRAFTED | 2026-12-09 |
| COMP-005 | DPIA screening (likely not required: no special-category data, no large-scale monitoring) | all data | GDPR Art. 35 | `docs/compliance/dpia/dpia-template.md` | NOT-STARTED | 2026-12-09 |
| COMP-006 | Privacy notice for a real deployment | product | GDPR Art. 13 | none (template has no real users) | N-A | 2026-12-09 |
