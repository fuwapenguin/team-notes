# Secret detector: code shapes and tests

Shapes of the filter/detector composition. Replace names with this repo's real ones (verify with
Grep) and cite `file:line` when you copy a real snippet into a skill or review.

## Detector catalogue

What the default scanner of the detector library covers depends on its version. Read the library's
detector list for the pinned version before relying on it (UNVERIFIED list, from one source repo:
AWS keys, GCP service-account JSON, Azure connection strings / storage keys, private keys, GitHub
tokens, LLM provider API keys, generic JWT, high-entropy fallback). Exclude the product's own JWTs
by context where they would be over-masked.
