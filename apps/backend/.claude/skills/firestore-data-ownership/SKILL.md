---
name: firestore-data-ownership
description: The data-ownership boundary between an external system of record (POS, ERP, CRM, commerce or payment platform) and Firestore in Team Notes - what the external system owns and must never be duplicated as authority, what Firestore owns, the TTL-cache rule and the "where does this go?" test. Use when deciding where a piece of data lives, before adding a Firestore collection, or before persisting any value read from an upstream API.
user-invocable: false
---

# Data ownership: system of record vs Firestore

When the product sits on top of an external system of record, the most important architectural
rule is: **never duplicate the system of record's truth into Firestore as an authority.**
Firestore holds only relationships and state the external system cannot express.

Keep a project table of both sides in the repo docs (the template below) and update it whenever
a collection or integration is added.

## The external system owns (read it; never become the authority)
Typical examples:
| Domain | Access |
|---|---|
| Product catalogue, variants, images | read via its API through the backend, TTL-cached |
| Live stock, availability, prices | read via its API at decision time |
| Taxes, discounts, promo codes, loyalty balances | read/apply via its API |
| Customer master record, purchase limits, history | linked by its customer id |
| Orders and fulfilment status | submitted to it; status via webhook or polling |
| Credentials for its hosted login/checkout | its ids and redirects only |

## Firestore owns (the external system has no concept of these)
| Domain | Example collections |
|---|---|
| App-only relationships (QR code ↔ location ↔ session) | `locations`, `sessions` |
| Pre-submit state (running cart/tab before it is sent) | `carts` |
| App profiles, favourites, saved items | `profiles`, `favorites` |
| App content (banners, curation) | `contentBanners` |
| Analytics events | `analyticsEvents` |
| Technical state | `idempotencyKeys`, `rateLimits` |

## The cache rule
You MAY cache an upstream read for performance, but:
- The cache has a **TTL**; on expiry, re-fetch. Key it by the dimensions that change the answer
  (location, channel, customer tier).
- A price, stock level, limit or loyalty balance used at a decision point (checkout, total,
  eligibility) is confirmed against the system of record, not read from the cache.
- Never write an upstream value into a Firestore document that another feature then treats as
  authoritative. A cached copy says so in its name and carries `fetchedAt` / `expiresAt`.
- Server-side cache only; the client never reads an upstream mirror directly.

## "Where does this go?"
- Is it a fact the system of record maintains (product, price, stock, order, tax, loyalty,
  customer limit)? → **System of record.** Read it, optionally TTL-cache it, never own it.
- Is it a relationship or pre-submit state the system of record cannot hold? → **Firestore.**
- Both? → Firestore stores only the external id plus app-only fields, and joins at read time.

## Wrong vs right
Wrong: on menu load, copy every product and price into a `products` collection and serve the
storefront from it. Stale prices, wrong totals, possible compliance breach.

Right: the backend fetches the catalogue for the requested location, returns it to the app, and
caches it server-side with a short TTL. Firestore holds none of it.

## Checklist
- [ ] The data is Firestore-ownable (relationship / app state), not upstream truth.
- [ ] Any upstream value is cached with a TTL, labelled as a cache, never persisted as authority.
- [ ] Values at a decision point are confirmed against the system of record.
- [ ] Upstream data is mapped leniently (unknown fields tolerated); see `zod-validation`.

## Related skills
`firestore`, `bff-callable-pattern`, `secrets-and-config`.
