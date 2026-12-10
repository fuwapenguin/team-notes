# Privacy and compliance: reference

Lookup tables for the `privacy-and-compliance` skill. The SKILL.md is the story. Country-specific rows are labelled; re-verify national rules and provider facts before relying on them.

## GDPR articles most often relevant

| Article | Title | Relevance in an app |
|---|---|---|
| Art. 4 | Definitions | (1) personal data, (11) consent, (12) breach, (15) health data |
| Art. 5 | Principles | Lawfulness, purpose limitation, minimisation, accuracy, storage limitation, integrity and confidentiality, accountability |
| Art. 6(1)(a) | Consent | Marketing, analytics, ads, optional features |
| Art. 6(1)(b) | Contract | Account, core features |
| Art. 6(1)(c) | Legal obligation | Fiscal records, legally required age checks |
| Art. 6(1)(f) | Legitimate interest | Audit trails, moderation, fraud prevention, some B2B contact data (balancing test required) |
| Art. 7 | Conditions for consent | Demonstrable, distinguishable, withdrawable as easily as given |
| Art. 8 | Child's consent (information society services) | Member-state age 13-16 |
| Art. 9 | Special categories | Prohibited unless an Art. 9(2) condition applies; 9(2)(a) explicit consent |
| Art. 12 | Transparent information, modalities | Plain language; respond to requests within one month |
| Art. 13 | Information when collected from the subject | Privacy notice content |
| Art. 14 | Information when not collected from the subject | Third-party contacts and leads: inform within one month or at first contact, including the source |
| Art. 15 | Access | Data export |
| Art. 16 | Rectification | Edit screens, auditable corrections |
| Art. 17 | Erasure | Account and record-level cascades |
| Art. 18 | Restriction | Restricted flag |
| Art. 20 | Portability | Machine-readable export |
| Art. 21 | Objection | Marketing opt-out, third-party objections |
| Art. 22 | Automated decisions | Human review where decisions have legal or similarly significant effect |
| Art. 25 | Privacy by design and by default | Optional settings default off, minimal collection |
| Art. 28 | Processors | DPA with every processor |
| Art. 30 | Records of processing activities | Internal register |
| Art. 32 | Security of processing | Access control, encryption, backups, restore tests |
| Art. 33 | Breach notification to authority | 72 hours |
| Art. 34 | Breach communication to subjects | Without undue delay if high risk |
| Art. 35 | DPIA | High-risk processing |
| Art. 37-39 | Data protection officer | Required for large-scale special-category processing or systematic monitoring as core activity |
| Art. 44-50 | International transfers | Adequacy, SCCs + TIA |
| Art. 82-83 | Compensation, fines | Up to EUR 20M or 4% of worldwide annual turnover |

## National specifics

**[NL] Netherlands**

| Topic | Source | Rule |
|---|---|---|
| Name | AVG | Dutch name of the GDPR; same text |
| Implementation act | UAVG | National specifics |
| Supervisory authority | UAVG | Autoriteit Persoonsgegevens (AP); breaches via its data-breach portal |
| Age of consent for information-society services | UAVG art. 5 | 16 |
| Cookies and tracking | Telecommunicatiewet art. 11.7a | Prior consent for any non-strictly-necessary cookie or similar technology |
| Fiscal record retention | Algemene wet inzake rijksbelastingen art. 52 | 7 years for financial and stock records |
| Medical records (only if a medical provider) | WGBO, BW art. 7:454 | 20 years; does not apply to non-medical services |
| Language | AP guidance | Privacy information available in Dutch for Dutch data subjects |

Other EU member states: check the national implementation act for the consent age, the supervisory authority and any national DPIA list.

**[US] (for projects with US data subjects or operations)**: state privacy laws (e.g. CCPA/CPRA for California residents), sector rules with their own record-keeping (SEC, OFAC screening records, tax). Retention periods there come from the specific regulation; verify per case with the legal owner. Never mix a US retention rule into an EU project without a reason.

## ISO/IEC 27001:2022 Annex A alignment

ISO 27001:2022 has 93 Annex A controls in 4 themes (A.5 organisational 37, A.6 people 8, A.7 physical 14, A.8 technological 34). ISO 27002:2022 is the implementation guidance. Alignment without certification keeps a future audit cheap.

| Control | Title | Typical evidence in a Firebase project |
|---|---|---|
| A.5.1 | Policies for information security | Skills, rules and CLAUDE.md |
| A.5.12-5.14 | Classification, labelling, transfer | Data inventory |
| A.5.15-5.18 | Access control, identity, authentication | Firebase Auth, rules, IAM |
| A.5.19-5.22 | Supplier relationships | Processor register with DPAs |
| A.5.23 | Cloud services | Project setup docs |
| A.5.24-5.28 | Incident management | Breach playbook and register |
| A.5.29-5.30 | Continuity, ICT readiness | Backups, PITR, restore test |
| A.5.33 | Protection of records | Retention registry, append-only audit logs |
| A.5.34 | Privacy and PII protection | This skill |
| A.8.2 | Privileged access rights | IAM per project, separate environments |
| A.8.3 | Information access restriction | Security rules with tests |
| A.8.4 | Access to source code | Branch protection, code owners |
| A.8.5 | Secure authentication | Auth providers, App Check |
| A.8.8 | Technical vulnerabilities | Dependency scanning, pen test |
| A.8.9 | Configuration management | CI, per-environment config |
| A.8.10 | Information deletion | Erasure cascade, retention sweeper |
| A.8.11 | Data masking | Log redaction |
| A.8.12 | Data leakage prevention | Rules, App Check, no PII in telemetry |
| A.8.13 | Information backup | Scheduled exports, PITR |
| A.8.15-8.16 | Logging, monitoring | Log retention, alerting on errors and rule denials |
| A.8.22 | Segregation of networks/environments | One project per environment |
| A.8.24 | Use of cryptography | Managed keys, TLS |
| A.8.25-8.33 | Secure development | Review agents, tests, CI |

## Templates

Controller identity (fill per project, in the privacy notice and docs):

```
Controller:     <legal entity, registration number>
Address:        <registered address>
Privacy email:  <privacy contact>
DPO:            <name + email, or "not required" with the Art. 37 reasoning>
Authority:      <supervisory authority of the main establishment>
```

Processor register row:

| Processor | Purpose | Data categories | Location of processing/storage | Transfer basis | DPA status | Retention at processor | Check date |
|---|---|---|---|---|---|---|---|

Retention registry entry:

| Collection | Clock field | Period | Action at expiry | Legal reason | Sweeper | Verified running (env, date) |
|---|---|---|---|---|---|---|

Consent record:

```
subjectId, purpose, status (granted | withdrawn), policyVersion, textVersion,
channel (app | web | paper), createdAt (server), actorId (if recorded by staff)
```

## Retention sweeper expectations

- Scheduled daily (`onSchedule` with explicit `timeZone`), region as the rest of the backend.
- Driven by a declarative registry, one entry per collection; bespoke sweepers only where the cascade differs.
- For each expired record: write a PII-free deletion audit entry, then delete or anonymise in batches (500 writes per batch maximum).
- Skip records still referenced by an active process; log the skip count.
- Use the same cascade as manual erasure.
- Emit a daily summary (counts per collection) and alert on errors or zero runs.
- Verified running on staging and prod before a launch gate passes.

## Data export expectations

- Callable, authenticated as the subject (or authorised staff for record-level requests).
- Collects every collection in the inventory linked to the subject, including subcollections and Storage file listings.
- Machine-readable JSON with ISO-8601 dates and a manifest.
- Written to a private Storage path; access via a short-lived signed URL or authenticated download; file deleted after a short window (e.g. 24 hours).
- Excludes other people's personal data that happens to be linked (redact or summarise).
