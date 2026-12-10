---
name: cloud-logging
description: Cloud Logging for Team Notes - structured logs from Cloud Functions (firebase-functions logger, severity, trace correlation), what never goes in a log, log-based metrics and alerts, bucket retention (_Default vs _Required), Data Access audit logs off by default, and retention/export options (sinks to BigQuery or Cloud Storage) with cost left as a decision. Use when writing backend logs, adding an alert, or planning log retention.
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/functions/writing-and-viewing-logs https://docs.cloud.google.com/logging/docs/agent/logging/configuration#special-fields https://docs.cloud.google.com/logging/docs/reference/v2/rest/v2/LogEntry https://docs.cloud.google.com/run/docs/logging https://docs.cloud.google.com/logging/quotas https://docs.cloud.google.com/logging/docs/buckets https://docs.cloud.google.com/logging/docs/routing/overview https://docs.cloud.google.com/logging/docs/audit https://docs.cloud.google.com/logging/docs/audit/configure-data-access https://docs.cloud.google.com/logging/docs/logs-based-metrics https://docs.cloud.google.com/logging/docs/alerting/log-based-alerts https://docs.cloud.google.com/logging/docs/export/configure_export_v2"
---

# Cloud Logging

Logs are for operating the system: what failed, where, how often. They are not an audit trail
for users (that is `audit-logging`, in Firestore) and not analytics (that is none).

Owners: reliability-engineer decides retention, alerts and SLO signals (`../../docs/ops/`);
data-architect decides what is personal data; certification-auditor reads the result as evidence.

## Never log personal data
A log line is copied into buckets, sinks, exports and support tickets, and is hard to delete.
- Never log: names, emails, phone numbers, addresses, free text a user typed, message bodies,
  tokens, API keys, auth headers, request/response bodies, file contents, health, biometric,
  pupil or minor data, precise location.
- Log instead: opaque ids (document id, internal user id), counts, durations, enum states, error
  codes from the project's error-code constants, the function name.
- Errors: log `error.code` and `error.message` of your own errors. Third-party error objects can
  embed the request (with headers or body); log a mapped summary, not the raw object.
- Paths matching `functions/src/auth/**` get a second look in review: these handlers log ids and
  outcomes only.
- If personal data reached a log by mistake: treat it as a data incident (see
  `incident-response` when installed); deleting log entries is limited, so fix the code first.

## Structured logging from Functions
Use the Firebase logger, not bare `console.log`:
```ts
import * as logger from "firebase-functions/logger";

logger.info("order.created", {orderId, itemCount: items.length, durationMs});
logger.warn("payment.retry", {orderId, attempt, code: err.code});
logger.error("payment.failed", {orderId, code: err.code});
```
- The last argument is a structured object and lands in `jsonPayload`, so it is filterable
  (`jsonPayload.orderId="..."`).
- Severity by method: `debug` DEBUG, `log`/`info` INFO, `warn` WARNING, `error` ERROR.
  `logger.write({severity: "CRITICAL" | "ALERT" | "EMERGENCY", message, ...})` for the rest.
- Message = a stable event name (`domain.event`), not a sentence with values in it. Values go in
  the object. Stable names make log-based metrics and alerts possible.
- Legacy `console.*` calls: `require("firebase-functions/logger/compat")` maps them, but note
  `console.warn` maps to ERROR there. Prefer migrating to `logger`.
- Firebase CLI 13.33.0+ adds execution ids to function logs automatically (`LOG_EXECUTION_ID=false`
  in the dotenv file turns it off). Use the execution id to follow one invocation.
- Max size of one log entry is about 256 KiB and cannot be raised. Never log whole documents.

### Trace correlation (HTTP functions)
2nd gen functions run on Cloud Run. To group your lines under the request log, set
`logging.googleapis.com/trace` to `projects/<project-id>/traces/<trace-id>`, with the trace id
taken from the `X-Cloud-Trace-Context` header (the part before `/`):
```ts
function traceFields(req) {
  const header = req.get("X-Cloud-Trace-Context");
  const project = process.env.GCLOUD_PROJECT;
  if (!header || !project) return {};
  const [trace] = header.split("/");
  return {"logging.googleapis.com/trace": `projects/${project}/traces/${trace}`};
}
logger.info("webhook.received", {...traceFields(req), source: "payments"});
```
Other recognised special fields: `logging.googleapis.com/spanId`, `logging.googleapis.com/trace_sampled`,
`logging.googleapis.com/labels`, `logging.googleapis.com/sourceLocation`, `httpRequest`.
Verify `GCLOUD_PROJECT` (or your project constant) is set in your runtime before relying on it.
For callables and event triggers there is no request header; use the execution id and your own
correlation id (e.g. `orderId`).

## Viewing
- `firebase functions:log --only <name> --project <id>` for a quick look.
- Logs Explorer for filters: `resource.type="cloud_run_revision" severity>=ERROR jsonPayload.message="payment.failed"`.
  Check the actual resource type of your functions in Logs Explorer before saving a filter.

## Log-based metrics and alerts
- **Log-based alert** (alert on a matching entry): for rare, always-bad events
  (`severity>=CRITICAL`, `payment.webhook_signature_invalid`). Set a notification rate limit;
  autoclose defaults to 7 days. Label extractors put fields (ids, codes) into the notification.
  It cannot count.
- **Log-based metric** (counter or distribution) + a Monitoring alerting policy: for rates and
  thresholds ("more than N `payment.failed` in 10 min"). User-defined log-based metrics are billed
  as Monitoring custom metrics. Configure how the policy treats missing data (metrics have gaps).
- Every alert has an owner, a runbook link (`../../docs/ops/runbooks/`) and a notification
  channel that a person reads. An alert nobody acts on gets deleted.
- Manage metrics and alert policies as code (`terraform-gcp`: `google_logging_metric`,
  `google_monitoring_alert_policy`) once Terraform is in place.

## Retention: what Google keeps by default
| Bucket | Holds | Default retention | Change? |
|---|---|---|---|
| `_Required` | Admin Activity, System Event (and Access Transparency) audit logs | 400 days | No |
| `_Default` | Everything else, incl. your function logs and Data Access audit logs | 30 days | Yes, per project: 1 to 3650 days |

- Retention beyond the default is charged (since 2023-04-01). Prices: the Google Cloud
  Observability pricing page. Do not copy prices into the repo.
- A user-defined bucket defaults to 30 days when not set.
- Locked buckets cannot have their retention changed; lock only after the decision is final.

## Audit logs: Data Access is off by default
- Admin Activity and System Event audit logs are always written and cannot be disabled.
- **Data Access audit logs (ADMIN_READ, DATA_READ, DATA_WRITE) are disabled by default** for all
  services except BigQuery. Turning them on can produce large volumes and extra cost.
- Enable per service or with `allServices` in the project IAM policy (`auditConfigs`), in the
  console (IAM & Admin > Audit Logs) or Terraform (`google_project_iam_audit_config`). With gcloud,
  edit only `auditConfigs` and keep `bindings` and `etag`, or you lock people out.
- Reading Data Access logs needs `roles/logging.privateLogViewer`; Editor is not enough.
- Cloud Storage Data Access logs can break authenticated browser downloads from
  `storage.cloud.google.com` (403); test before enabling on prod.
- Certification track: a CI or scheduled check that the agreed Data Access config is present on
  `none`. The decision of which services and log types is reliability-engineer +
  certification-auditor; record it as an ADR.

## Longer retention and export (cost: decide later)
Options, cheapest to explain first. Each has a cost; none is chosen by default.
1. Raise `_Default` retention on prod (simple; charged retention).
2. A user-defined log bucket for the logs you must keep (e.g. security-relevant), with its own
   retention, plus an exclusion on `_Default` so they are not stored twice.
3. A sink to **Cloud Storage** (cheap long-term archive; JSON files; first entries can take hours
   since they are batched hourly). Pair with bucket retention/lock if it serves as evidence
   (`none`).
4. A sink to **BigQuery** (queryable; use partitioned tables; storage and query cost apply;
   see `bigquery-export-pipelines` for partitioning and expiration).
- Sinks route new entries only; plan before you need the history.
- After creating a sink, grant its writer identity on the destination: `roles/logging.logWriter`
  plus `roles/bigquery.dataEditor` (BigQuery) or `roles/storage.objectCreator` (Cloud Storage).
- Exclusion filters stop storage in a bucket but do not reduce `entries.write` calls; user-defined
  log-based metrics still count excluded entries.
- Write the decision (what, how long, where, estimated cost with its assumption) in
  `../../docs/ops/log-retention.md`. Until then, record the open decision there.

## Review checklist
- [ ] No personal data or secrets in any new log line (check objects, not only messages).
- [ ] Stable event names; values in the structured object.
- [ ] Right severity (WARNING for handled retries, ERROR for failures that need a look).
- [ ] New alert has owner, runbook and a real channel.
- [ ] Retention or sink change has a written decision and cost note.

## References
- `references/queries-and-gcloud.md`: Logs Explorer filters and gcloud commands for sinks,
  buckets and audit config.
