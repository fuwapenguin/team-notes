---
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://docs.cloud.google.com/sdk/gcloud/reference/logging/sinks/create https://docs.cloud.google.com/sdk/gcloud/reference/logging/buckets/update https://docs.cloud.google.com/sdk/gcloud/reference/logging/metrics/create https://docs.cloud.google.com/logging/docs/export/configure_export_v2 https://docs.cloud.google.com/logging/docs/audit/configure-data-access https://docs.cloud.google.com/logging/quotas"
---

# Logging commands and filters

Every command takes `--project` with one project id. Run against a dev project from `demo-team-notes` first. Commands that change
`none` need the owner's approval (the protect-prod hook blocks them otherwise).
Once Terraform manages logging config, change it there instead (see `terraform-gcp`).

## Filters (Logs Explorer)
```
severity>=ERROR
jsonPayload.message="payment.failed"
jsonPayload.orderId="<id>"
logName:"cloudaudit.googleapis.com%2Factivity"      # Admin Activity audit log
logName:"cloudaudit.googleapis.com%2Fdata_access"   # Data Access audit log
protoPayload.methodName:"SetIamPolicy"              # IAM policy changes
```
Check the `resource.type` of your functions in Logs Explorer before saving a filter.

## Retention
```bash
gcloud logging buckets update _Default --location=global --retention-days=<days> --project <id>
```
- `_Default`: 1 to 3650 days per project. `_Required`: fixed 400 days.
- `--locked` makes the retention unchangeable. Lock only after a written decision.

## Sinks
```bash
# Cloud Storage archive
gcloud logging sinks create <sink> storage.googleapis.com/<bucket> \
  --log-filter='<filter>' --project <id>

# BigQuery (partitioned tables instead of dated tables)
gcloud logging sinks create <sink> bigquery.googleapis.com/projects/<project>/datasets/<dataset> \
  --log-filter='<filter>' --use-partitioned-tables --project <id>
```
- The response may include `writerIdentity`. Grant it, on the destination:
  `roles/logging.logWriter` plus `roles/bigquery.dataEditor` (dataset) or
  `roles/storage.objectCreator` (bucket). No `writerIdentity` in the response: no grant needed.
- `--exclusion=name=<n>,filter=<f>` (repeatable) drops entries from this sink.
- Destination must be write-enabled (a linked BigQuery dataset is read-only and cannot be one).

## Log-based metric
```bash
gcloud logging metrics create payment_failed_count \
  --description="payment.failed events" \
  --log-filter='jsonPayload.message="payment.failed"' --project <id>
```
Distribution metrics or extra labels: `--config-from-file=<yaml|json>`.

## Data Access audit logs (gcloud)
```bash
gcloud projects get-iam-policy <id> --format=json > policy.json
# edit ONLY the auditConfigs section; keep bindings and etag as they are
gcloud projects set-iam-policy <id> policy.json
```
Example `auditConfigs` entry:
```json
"auditConfigs": [
  {"service": "allServices",
   "auditLogConfigs": [{"logType": "ADMIN_READ"}, {"logType": "DATA_WRITE"}]}
]
```
Which services and log types (DATA_READ is the large one) is a recorded decision, not a default.

## Limits worth knowing
- One log entry: about 256 KiB, cannot be raised.
- `entries.write`: 10 MB per request.
