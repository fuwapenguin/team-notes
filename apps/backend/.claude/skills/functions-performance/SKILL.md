---
name: functions-performance
description: Performance of Team Notes Cloud Functions (2nd gen) - cold starts, lazy init and imports, onInit, min/max instances, concurrency, memory and CPU, timeouts, N+1 Firestore reads, fan-out through queues, measuring before tuning. Use when a function is slow, costly or times out, when setting instance options, or when reviewing backend performance. Not for app-side performance (use flutter-performance).
user-invocable: false
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://firebase.google.com/docs/functions/tips https://firebase.google.com/docs/functions/manage-functions https://docs.cloud.google.com/run/docs/about-concurrency https://firebase.google.com/docs/firestore/query-data/queries https://firebase.google.com/docs/firestore/best-practices https://docs.cloud.google.com/nodejs/docs/reference/firestore/latest/firestore/firestore https://unpkg.com/firebase-functions@7.4.0/lib/v2/options.d.ts"
---

# Cloud Functions performance (2nd gen)

Measure first. A setting changed without a before/after number is a guess. Who does what:
app-performance-auditor finds code-level issues (read-only); reliability-engineer owns instance
settings, capacity and their cost; the main session changes code. Any setting that costs money
at idle (min instances) needs the owner's yes.

Numbers below were verified on 2026-10-10 from the sources in the frontmatter; re-check them
before relying on them.

## 1. Measure
- Latency and instance counts: Cloud Monitoring for the function's Cloud Run service (request
  latency percentiles, container instance count, startup latency), see `firebase-observability`.
- Cold vs warm: log one structured line at module load (`coldStart: true` on the first request
  of an instance) and compare p50/p95 for both.
- Firestore reads per call: count in tests with the emulator, or log `reads` per handler.
- Record the baseline in the PR or the ops doc before changing anything.

## 2. Cold starts
- **Load only what this function needs.** Module load time of dependencies adds to every cold
  start. Keep heavy SDKs (PDF, image, AI, payment) out of the shared top-level import graph.
- **Lazy-initialise expensive globals** on first use and reuse them across invocations of the
  same instance. Unused eagerly-initialised globals waste time on every cold start.
- **Lazy imports** for heavy modules used by one handler:
```ts
let pdf: typeof import("./pdf/render.js") | undefined;
export const exportReport = onCall(async (req) => {
  pdf ??= await import("./pdf/render.js");
  return pdf.render(/* ... */);
});
```
- **One entry file that re-exports everything** loads every module for every function. Split
  exports so each function's import graph stays small, or use lazy imports per handler.
- **Deploy-time initialisation:** code at top level also runs during deployment discovery. Use
  the `onInit()` hook (exported from `firebase-functions/v2`; check the import path for the
  installed major) for initialisation that should run only in the deployed function.
- **Do not start background work** that outlives the response. After the function returns, the
  instance gets no CPU; un-awaited promises stall or break the next invocation. Await
  everything (logging flushes included).
- **Min instances** keep instances warm and reduce cold starts. They are billed at idle rates.
  Use them only on latency-critical, user-facing paths with a measured cold-start problem, and
  prefer setting them per function over globally.

## 3. Instance options
Set in code (`setGlobalOptions` for defaults, per-function options for exceptions):
| Option | Facts | Guidance |
|---|---|---|
| `memory` | Default CPU is 1 for 128 MB to 2 GB, 2 for 4 and 8 GB, 4 for 16 GB | Raise for memory-bound work (images, PDFs), measured |
| `cpu` | Number, or `"gcf_gen1"` for 1st-gen-like defaults | `gcf_gen1` applies 1st gen CPU defaults; concurrency needs at least 1 full CPU, so check what it gives before combining them |
| `concurrency` | Default 80, range 1 to 1000; needs at least 1 full CPU (default 1 otherwise) | Keep the default for I/O-bound handlers (most callables). Lower it for CPU-heavy work. Concurrency 1 makes scaling worse in spikes. |
| `minInstances` | Billed at idle rates | Latency-critical only, the owner approves cost |
| `maxInstances` | Caps scale-out | Protects downstream systems and cost; set on every function that calls a rate-limited vendor |
| `timeoutSeconds` | Max 3600 s HTTP and callable, 1800 s scheduled and task queue, 540 s other event functions | Keep low; long work goes to a task queue |

With concurrency above 1, global state is shared by concurrent requests in one instance:
- No per-request data in module-level variables.
- Clients (Firestore, HTTP agents) are safe to share; caches need a TTL and a size bound.
- Memory must hold several requests at once; size `memory` for that.

## 4. Firestore access
- **N+1 reads.** A `get()` per item in a loop is the most common slow path. Replace with:
  - `db.getAll(...refs)` to fetch known documents in one call (chunk large lists);
  - one query with `in` (up to 30 equality values on one field) where it fits;
  - denormalising the few fields a list needs onto the parent, kept in sync by a trigger
    (`firestore-trigger-pattern`).
- **Parallel, not serial.** Independent reads: `Promise.all`. Independent writes: a batch, or
  `BulkWriter` for many (ramps up per the 500/50/5 rule; not atomic).
- **Bound every query** with `limit` and pagination (`pagination-search-patterns`). Scheduled
  jobs page with a cursor and stop at a time budget, then re-enqueue.
- **Transactions** short: reads first, no external calls inside (a transaction may run more than
  once on contention).
- **Hot documents.** A counter or status doc written by every request serialises them; use
  distributed counters or move the aggregate to a scheduled job.
- **Region.** Functions in `europe-west4`, next to the Firestore location `eur3`;
  cross-region calls add latency to every read.

## 5. Fan-out
A user action that touches many documents or calls slow vendors does not run inside the callable.
- The callable validates, writes a run record (`firestore` run/job records) and enqueues work
  (Cloud Tasks task-queue function or Pub/Sub), then returns the run id. The client watches the
  run record.
- Each task handles a bounded chunk and is idempotent (retries happen).
- Triggers that fan out write in chunks and are resumable; bulk imports mark documents so
  per-document triggers skip them (`firestore-trigger-pattern`).
- Watch for cascades: one write → trigger → writes → more triggers. Draw the chain in the PR
  when a trigger writes to a collection that has triggers.
- `maxInstances` on queue consumers protects vendors and Firestore hot spots.

## 6. External calls
- Reuse HTTP clients and keep-alive agents at global scope.
- Set timeouts on every outbound call shorter than the function timeout; retry with backoff
  only on idempotent calls.
- Cache vendor reads with a TTL where `firestore-data-ownership` allows it.

## Review checklist
- [ ] Baseline measured; the change states the expected effect.
- [ ] No heavy top-level imports or eager clients that most handlers do not use.
- [ ] No un-awaited promises after return.
- [ ] No per-item reads in loops; queries bounded.
- [ ] Long or wide work goes through a queue with idempotent chunks.
- [ ] Instance options set with a reason; min instances approved; max instances on vendor callers.
- [ ] No per-request state in globals when concurrency > 1.

## Related skills
`firestore`, `firestore-trigger-pattern`, `bff-callable-pattern`, `firebase-observability`,
`gcp-cost-guard`, `pagination-search-patterns`.
