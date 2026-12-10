---
name: privacy-and-compliance
description: GDPR (AVG in the Netherlands) framework for Team Notes — data inventory and lawful basis per data category, special categories (Art. 9) and explicit consent, consent records, data subject rights (access, rectification, erasure with cascade or anonymise-in-place, portability, objection), retention registry and sweepers, EU data residency and international transfers, no personal data in logs, breach notification within 72 hours, DPIA triggers. Country-specific items are labelled. Use whenever touching personal data, consent, account deletion, data export, security rules, backups, logging, analytics, a new third-party processor, or anything that asks "are we allowed to do this?".
---

# Privacy and compliance

Open-source Flutter + Firebase template: team notes with roles, audit log and GDPR export/delete, running on the Firebase emulators. The baseline is the **GDPR** (Regulation (EU) 2016/679); national implementation acts add specifics (labelled **[NL]**, **[US]** etc. below and in [reference.md](reference.md)). Every piece of code that touches personal data respects this skill. When in doubt, stop and ask the owner.

This skill is guidance for building compliant software, not legal advice. Legal decisions (lawful basis for a new purpose, DPIA outcome, transfer basis, retention periods) are made and recorded by the legal owner; code and agents draft, flag and implement.

Project-specific facts (inventory, retention numbers, processors, open items) live in the project's compliance docs under `../../docs/`, not in this skill. Fast-changing facts (provider data locations, adequacy decisions) carry a check date and are re-verified before use.

## Data inventory and lawful basis

Every personal-data category has one row in the project's data inventory:

| Data | Category | Lawful basis (Art. 6, plus Art. 9 condition if special) | Stored where | Retention clock | Retention |
|---|---|---|---|---|---|

Typical bases:

| Processing | Usual basis |
|---|---|
| Account, profile, core features the user signed up for | Art. 6(1)(b) contract |
| Payments, invoices, fiscal records | 6(1)(b) contract + 6(1)(c) legal obligation |
| Age check where the law requires it | 6(1)(c) legal obligation |
| Audit trails, moderation, fraud prevention, security logs | 6(1)(f) legitimate interest (with a documented balancing test) |
| Data about third parties the user manages (customers, contacts, leads) | 6(1)(b)/(f) of the controller; record the basis **per record** when it varies |
| Marketing, analytics, personalised ads, non-essential cookies/SDKs | 6(1)(a) consent |
| Push tokens | Necessary for the push feature the user turned on; check consent rules for marketing pushes |

- A purpose without a basis in the inventory is not built.
- Where the basis varies per record (e.g. third-party contact or lead data: consent vs legitimate interest), store it on the record (`legalBasis`, `source`, and `consentGivenAt` when consent) and enforce the required fields in security rules (Pattern B in `firestore-security-patterns`).
- Data obtained not from the person themselves triggers Art. 14 information duties (inform them at first contact or within one month, including the source). Outreach templates carry that notice.

## Special categories (Art. 9)

Art. 9(1) categories: racial or ethnic origin, political opinions, religious or philosophical beliefs, trade-union membership, genetic data, biometric data used to identify a person, health data, sex life or sexual orientation. Gender on its own is not listed, but treat any optional sensitive profile field with the same care.

- Processing needs an Art. 9(2) condition in addition to an Art. 6 basis. For consumer apps this is almost always **explicit consent (9(2)(a))**. Do not claim 9(2)(h) (health care) unless the controller actually provides health care.
- Health-adjacent intake (allergies, medications, contraindications, skin or body conditions) counts as health data.
- Large-scale special-category processing triggers a **DPIA** before launch.
- Special-category fields never go to logs, crash reports, analytics, push bodies, AI prompts to non-approved processors, or exports to third parties.

## Consent

Valid consent (Art. 4(11), Art. 7) is freely given, specific, informed, unambiguous, and as easy to withdraw as to give.

- Separate, unticked controls per purpose; never bundled with terms acceptance; core features do not depend on optional consents.
- Explain why the data is collected, in plain language (en, nl), next to the control.
- Store a consent record: subject, purpose, granted/withdrawn, timestamp (server), text/policy version, channel. Consent records are append-only.
- Withdrawal stops the processing immediately and, for consent-only data, deletes or stops using that data.
- Show the privacy policy and terms before account creation; record accepted versions and times.
- Analytics, ads and non-essential SDKs initialise only after consent (consent management platform on mobile, cookie banner on web). Default off.
- Minors: the age for consent to information-society services is set per member state (13-16). **[NL]** 16 (UAVG art. 5). Products aimed at or likely used by minors need an age check and parental-consent design; decide with the legal owner.

## Data subject rights (Art. 15-22)

Respond without undue delay and within one month (Art. 12(3)). Each right has a documented path; self-service is preferred over manual handling.

| Right | Implementation pattern |
|---|---|
| Access (15) | Export of all personal data held about the subject (same generator as portability) |
| Rectification (16) | Edit screens; corrections of records that must stay auditable go through an append-only correction (original preserved, reason mandatory, audit entry) |
| Erasure (17) | Account-level cascade callable; record-level erasure for data subjects who are not users (contacts, leads); see below |
| Restriction (18) | A `restricted` flag that excludes the record from processing except storage |
| Portability (20) | Machine-readable JSON export via callable, written to a private Storage path, short-lived access, then deleted |
| Objection (21) | Marketing and notification toggles take effect immediately; third-party objections erase or suppress the record |

### Erasure patterns

- **Account deletion** is a backend callable: it deletes or anonymises every document, subcollection, Storage file, membership and token belonging to the user, writes a minimal PII-free deletion audit record, then deletes the Auth user. It is safe to re-run after a partial failure. Reachable in-app (store requirement); requires recent authentication; see `authentication-flow`.
- **Grace period (optional)**: remove direct identifiers immediately and disable the Auth user; hard-delete the rest after a short, documented window (at most 30 days). Never keep identifiable data through the window.
- **Anonymise in place** where aggregates must survive (financial or analytics records): clear every direct identifier and every free-text field that could contain personal or special-category data; keep only non-identifying fields (date, service, amount, staff). It must be genuine anonymisation, not pseudonymisation (no key that can re-link).
- **Legal retention wins over erasure** for records the law requires you to keep (fiscal, e.g. **[NL]** 7 years): keep them, minimised, and exclude them from other processing.
- Record-level erasure for non-users (customer contacts, leads) goes through a callable gated by permission; client delete rules are `if false` so the callable (and its cascade and audit) is the only path.
- The retention sweeper erases through the **same** cascade as manual erasure.

## Retention

- Every collection holding personal data has a registry entry: retention clock field, period, action at expiry (delete, anonymise, archive), and the legal reason for the period.
- A scheduled sweeper (daily, in `europe-west4`, with `timeZone`) walks a declarative registry (`RETENTION_POLICIES`), writes a PII-free deletion audit entry, deletes or anonymises in batches, skips records still referenced by an active process, and logs counts per collection.
- Sweepers are not "done" until verified running on staging and prod (Cloud Scheduler job exists, last run succeeded, counts plausible).
- Typical anchors (confirm with the legal owner per project): fiscal and financial records **[NL]** 7 years; audit logs as long as needed for the purpose; unconverted leads or anonymous enquiries short (e.g. 90 days); deleted accounts no longer than the grace window; analytics per provider settings, set explicitly.
- Backups follow retention too: document how long exports/PITR keep deleted data.

## Residency and international transfers

- Default: all storage and processing in the EU. Functions in `europe-west4`, Firestore in `eur3`, Storage buckets in EU locations. Staging and prod buckets are created in the EU explicitly.
- Some Google services process outside the EU regardless of project region (verify on Firebase's privacy and data-location pages, dated): e.g. Firebase Authentication was documented as US-processed at the last check (2026-09-30), and default Cloud Logging buckets may be `global`. Register each one as a transfer; never describe it as EU-hosted in notices.
- **Any new processor** (analytics, crash reporting, email, AI/LLM provider, CRM, payment, integration) needs, before real personal data flows to it: a DPA, an entry in the processor register, a DPIA screening, and outside the EEA a transfer basis (an adequacy decision such as the EU-US Data Privacy Framework where the importer is actively certified for that data, otherwise SCCs with a transfer impact assessment). Code may be built and merged behind a disabled flag while this is drafted; enabling it for real data is the legal owner's call against the register.
- AI/LLM calls: verify the model's processing region and data-use terms (no training on our data) before enabling; send the minimum data; no special-category data unless the DPIA covers it.
- Adequacy decisions can be challenged; re-assess transfer bases when that happens.

## Logging and telemetry

- **No personal data in logs**: no emails, names, phone numbers, addresses, IPs, push or OAuth tokens, message bodies, free text, special-category values, or generated content that may contain them. Log ids (uid, document ids), error codes and counts.

```typescript
logger.info("Account created", { uid });          // ok
logger.info(`Account created for ${email}`);      // never
```

- Crash reporting and error telemetry scrub payloads client- and server-side; send exception type and code, a pseudonymous id, and non-personal context only. They are processors and need the register entry above.
- Never `catch (_) {}` around auth, rules or storage failures; surface them through the error mapper so security-relevant failures are visible.

## Security of processing (Art. 32)

- Encryption at rest (Google-managed) and TLS in transit are the baseline; the controls that matter are access rules, App Check, least-privilege IAM, separate projects per environment, secret management, backups with tested restore, and monitoring. See `firestore-security-patterns` and `firebase-gcp`.
- No client writes to backend-only collections (user creation, memberships, consent records, submitted special-category forms).
- No App Check bypass in staging or prod; debug tokens are local only.
- Audit trails record who did what (`actorUid`, scope id, action, timestamp) without copying personal data into the log entry.

## Breach notification (Art. 33-34)

On discovering a personal data breach (unauthorised access, accidental exposure, lost credentials, leaked backup or export):

1. **Contain**: revoke tokens and sessions, rotate secrets, disable affected functions or rules.
2. **Assess**: which subjects, which categories, special categories or third-party data involved, likely risk.
3. **Notify the supervisory authority within 72 hours** of becoming aware, unless the breach is unlikely to result in a risk. **[NL]** Autoriteit Persoonsgegevens, via its data-breach notification portal.
4. **Notify data subjects** without undue delay when the risk to them is high (Art. 34).
5. **Record** every breach in the internal breach register (Art. 33(5)), including ones not notified, with the reasoning.

Processors notify the controller without undue delay. A written playbook with named contacts exists before launch.

## DPIA (Art. 35)

A DPIA is required before processing likely to result in high risk, notably: large-scale special-category data, systematic monitoring, large-scale profiling or automated decisions with significant effects, large-scale processing of data about people who did not provide it (lead generation, scraping), new technology such as AI on personal data. The supervisory authority's list adds national triggers. Draft early; the legal owner approves before launch of that processing.

## Hard rules

1. No new purpose or data category without an inventory row and lawful basis.
2. No special-category data without an Art. 9 condition (explicit consent recorded at collection) and a DPIA when at scale.
3. No personal data to a processor or outside the EEA before the DPA, register entry and transfer basis are approved.
4. No personal data in logs, crash reports, analytics events or push bodies.
5. Every new collection holding personal data gets, in the same change: an inventory row, a retention registry entry with sweeper coverage, a security-rules block with tests, and inclusion in export and erasure.
6. Records whose basis varies carry `legalBasis` (and `source`, consent timestamp) enforced by rules.
7. Consent is separate, unticked, versioned, timestamped and withdrawable.
8. Erasure and the retention sweeper share one cascade; anonymisation is genuine.
9. Payments, minors, biometrics, AI on personal data, and new third-party integrations get a compliance review before merge.

## When reviewing a change, check

- [ ] New fields or collections with personal data are in the inventory, retention registry, export and erasure
- [ ] Lawful basis exists; special category handled
- [ ] Rules restrict access to the data subject or authorised members
- [ ] No personal data in logs, telemetry, notifications or AI prompts
- [ ] New processor registered with transfer basis
- [ ] Consent UI separate, unticked, versioned
- [ ] User-facing texts and privacy notice updated

Reference material (GDPR articles, national specifics, ISO 27001:2022 mapping, register templates, sweeper expectations): [reference.md](reference.md).
