# Contract template

Copy to `../../docs/architecture/api/<functionName>.md`. The schema in code is the source of
truth; this doc explains it and records history. Unknowns are `OPEN`.

```markdown
# <functionName>
> Status: proposed | live | deprecated (removal when min version >= x.y.z) | removed
> Schema: `<path to Zod schema>` · Client model: `<path to Dart model>`

## Purpose
One sentence: what the caller wants done.

## Transport and access
- Transport: callable | HTTP (method, path) | webhook (sender)
- Auth: signed in | role >= <role> in workspace | admin claim | none (webhook: signature check)
- App Check: enforced | not (reason) · replay protection: yes | no
- Region: per global options

## Request
| Field | Type | Required | Rules | Since app version |
|---|---|---|---|---|
| `idempotencyKey` | string (UUID) | yes | one per user intent | 1.0.0 |

## Response
| Field | Type | Always present | Notes | Since |
|---|---|---|---|---|

## Errors
| Code | Status | When | Client behaviour |
|---|---|---|---|
| `TN_NOT_AUTHENTICATED` | unauthenticated | no auth | sign-in screen |
| `TN_VALIDATION_FAILED` | invalid-argument | schema fails | show field errors |
| `TN_APP_VERSION_UNSUPPORTED` | failed-precondition | below minimum | update-required screen |

## Side effects
- Writes: …
- External calls: …
- Idempotency: key scope, stored result, TTL
- Rate limit: …

## Compatibility
- Oldest app version calling this: x.y.z (source: logs by version, date)
- Fixtures: `test/contracts/<functionName>/`

## History
| Date | Change | Safe or breaking | Mitigation |
|---|---|---|---|

## OPEN
- …
```
