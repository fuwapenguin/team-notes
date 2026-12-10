# Firestore and Storage rules — examples

Copy-paste blocks for the patterns in [SKILL.md](SKILL.md). Rename the collection, the scope field (`tenantId` here; use the project's own: workspace, team, project, school) and the field lists. Collection names are illustrative.

## Helpers (top of firestore.rules)

```
rules_version = '2';

service cloud.firestore {
  match /databases/{database}/documents {

    function isSignedIn() {
      return request.auth != null;
    }

    function isOwner(uid) {
      return isSignedIn() && request.auth.uid == uid;
    }

    function isAdmin() {
      return isSignedIn() && request.auth.token.admin == true;
    }

    function isMember(tenantId) {
      return isSignedIn() &&
             request.auth.uid in
               get(/databases/$(database)/documents/tenants/$(tenantId)).data.memberIds;
    }

    function userData() {
      let path = /databases/$(database)/documents/users/$(request.auth.uid);
      return exists(path) ? get(path).data : null;   // user doc may not exist right after sign-up
    }

    function isActive() {
      let data = userData();
      return data != null && data.accountStatus in ['active', 'warned'];
    }

    // ... collection blocks below ...
  }
}
```

`userData()` costs `exists()` + `get()`; call it once per rule.

## Pattern A — scoped CRUD

Path-scoped (preferred):

```
match /tenants/{tenantId}/assets/{assetId} {
  allow read, delete: if isMember(tenantId);
  allow create:       if isMember(tenantId);
  allow update:       if isMember(tenantId);
}
```

Field-scoped (top-level collection):

```
match /contacts/{contactId} {
  allow read, delete: if isMember(resource.data.tenantId);
  allow create:       if isMember(request.resource.data.tenantId);
  allow update:       if isMember(resource.data.tenantId)
                      && request.resource.data.tenantId == resource.data.tenantId;
}
```

## Pattern B — scoped CRUD with required fields

```
match /tenants/{tenantId}/leads/{leadId} {
  allow read, delete: if isMember(tenantId);
  allow create: if isMember(tenantId)
    && request.resource.data.keys().hasAll(['tenantId', 'name', 'legalBasis'])
    && request.resource.data.tenantId == tenantId
    && request.resource.data.name is string
    && request.resource.data.legalBasis is string;
  allow update: if isMember(tenantId)
    && request.resource.data.tenantId == resource.data.tenantId;
}
```

`hasAll` rejects missing keys only; the `is string` checks reject `null`.

## Pattern C — append-only

```
match /tenants/{tenantId}/auditEntries/{entryId} {
  allow read: if isMember(tenantId);
  allow create: if isMember(tenantId)
    && request.resource.data.keys().hasAll(['tenantId', 'type', 'actorUid', 'createdAt'])
    && request.resource.data.actorUid == request.auth.uid;
  allow update, delete: if false;
}
```

Corrections are new entries that reference the wrong one. Server-managed fields are updated through the Admin SDK.

## Pattern D — backend-only writes

```
match /tenants/{tenantId}/members/{uid} {
  allow read: if isMember(tenantId);
  allow create, update, delete: if false;
}

match /payments/{paymentId} {
  allow read: if isSignedIn()
    && (resource.data.payerUid == request.auth.uid
        || resource.data.recipientUid == request.auth.uid);
  allow create, update, delete: if false;
}
```

Fully internal (even reads blocked):

```
match /deletedUsersAudit/{recordId} {
  allow read, create, update, delete: if false;
}
```

## Pattern E — self-service on the user's own doc

Whitelist form (preferred):

```
match /users/{uid} {
  allow read: if isOwner(uid);
  allow create: if false;                 // auth trigger / profile callable writes it
  allow update: if isOwner(uid)
    && request.resource.data.diff(resource.data).affectedKeys().hasOnly([
         'firstName', 'lastName', 'phoneNumber', 'avatarUrl',
         'notificationSettings', 'acceptedTermsAt', 'acceptedPrivacyPolicyAt'
       ]);
  allow delete: if false;                 // account-deletion callable cascades
}
```

Blocklist form (weaker; new server fields are writable until added):

```
allow update: if isOwner(uid)
  && !request.resource.data.diff(resource.data).affectedKeys()
       .hasAny(['role', 'accountStatus', 'warningCount', 'isPremium']);
```

Public profile read: `allow read: if isOwner(uid) || (isSignedIn() && resource.data.isProfilePublic == true);`. Prefer a separate public-profile doc with only the public fields; a read rule grants the whole document.

## Pattern F — value-validated update

```
match /productVariants/{variantId} {
  allow read, delete: if isMember(resource.data.tenantId);
  allow create: if isMember(request.resource.data.tenantId)
    && request.resource.data.keys().hasAll(['tenantId', 'productId', 'priceMinor', 'currency'])
    && request.resource.data.priceMinor is int && request.resource.data.priceMinor > 0;
  // unchanged OR valid: blocks "create valid, then update to 0" while legacy rows stay editable
  allow update: if isMember(resource.data.tenantId)
    && request.resource.data.tenantId == resource.data.tenantId
    && (request.resource.data.priceMinor == resource.data.priceMinor
        || (request.resource.data.priceMinor is int && request.resource.data.priceMinor > 0));
}
```

No legacy rows: drop the `==` branch and require `> 0`.

## Pattern G — participants only

```
match /friendships/{friendshipId} {
  function isParticipant() {
    return isSignedIn() &&
      (resource.data.uid1 == request.auth.uid || resource.data.uid2 == request.auth.uid);
  }
  allow read, update, delete: if isParticipant();
  allow create: if isActive()
    && (request.resource.data.uid1 == request.auth.uid
        || request.resource.data.uid2 == request.auth.uid);
}
```

Restrict which fields an update may change if the doc has server-managed state.

## Public read, gated by visibility, with author enforcement

```
match /places/{placeId} {
  allow read: if isSignedIn() && resource.data.status == 'active';
  allow create: if isActive() && request.resource.data.createdByUid == request.auth.uid;
  allow update: if isActive()
    && (isOwner(resource.data.createdByUid) || isAdmin())
    && request.resource.data.createdByUid == resource.data.createdByUid;
  allow delete: if isAdmin();

  match /reviews/{reviewId} {
    allow read: if isSignedIn();
    allow create: if isActive() && request.resource.data.authorUid == request.auth.uid;
    allow update: if isOwner(resource.data.authorUid)
      && request.resource.data.authorUid == resource.data.authorUid;
    allow delete: if isOwner(resource.data.authorUid) || isAdmin();
  }
}
```

A query must include `where('status', isEqualTo: 'active')` or it is rejected.

## Status-only update (notifications)

```
match /notifications/{notificationId} {
  allow read: if isOwner(resource.data.userId);
  allow update: if isOwner(resource.data.userId)
    && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status']);
  allow create, delete: if false;          // backend creates
}
```

## Field-level shape and pipeline status

```
allow create: if isOwner(request.resource.data.userId)
  && request.resource.data.keys().hasOnly(['id', 'userId', 'name', 'status', 'createdAt', 'updatedAt'])
  && request.resource.data.name is string
  && request.resource.data.name.size() <= 200
  && request.resource.data.status in ['draft', 'pendingGeneration'];   // 'completed' is backend-only
```

## Anti-patterns

Two `get()` calls where one would do:

```
// Don't: 2 billed reads per evaluation.
allow read: if get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'manager'
  && get(/databases/$(database)/documents/tenants/$(tenantId)).data.active == true;

// Do: one membership get(); "active" moves to app logic or a subset collection.
allow read: if isMember(tenantId);
```

Expensive check first:

```
allow update: if isAdmin() || isOwner(resource.data.userId);   // don't (if isAdmin does a get())
allow update: if isOwner(resource.data.userId) || isAdmin();   // do
```

Blanket write:

```
allow write: if isMember(tenantId);                           // don't: was delete intended?
allow read, update, delete: if isMember(tenantId);            // do
allow create: if isMember(tenantId);
```

Tenancy from the incoming doc on update:

```
allow update: if isMember(request.resource.data.tenantId);    // don't: re-parenting
allow update: if isMember(resource.data.tenantId)
  && request.resource.data.tenantId == resource.data.tenantId; // do
```

Granting wildcard:

```
match /{document=**} { allow read, write: if isSignedIn(); }  // never
```

## Storage

```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    function isSignedIn() { return request.auth != null; }

    match /users/{uid}/avatar.jpg {
      allow read: if isSignedIn();
      allow write: if isSignedIn() && request.auth.uid == uid
        && request.resource.size < 1 * 1024 * 1024
        && request.resource.contentType.matches('image/.*');
    }

    match /tenants/{tenantId}/uploads/{fileName} {
      allow read: if isSignedIn()
        && request.auth.uid in firestore.get(/databases/(default)/documents/tenants/$(tenantId)).data.memberIds;
      allow write: if isSignedIn()
        && request.auth.uid in firestore.get(/databases/(default)/documents/tenants/$(tenantId)).data.memberIds
        && request.resource.size < 10 * 1024 * 1024
        && request.resource.contentType.matches('image/(jpeg|png|webp)');
    }

    match /generated/{path=**} {
      allow read: if isSignedIn();
      allow write: if false;                // backend-only (thumbnails, QR codes, exports)
    }
  }
}
```

Each `firestore.get` in Storage rules is a billed read per object access.

## Emulator test harness

```typescript
import { readFileSync } from "node:fs";
import {
  initializeTestEnvironment, assertSucceeds, assertFails,
} from "@firebase/rules-unit-testing";

const env = await initializeTestEnvironment({
  projectId: "demo-rules-test",          // demo- prefix: emulator only, never a real project
  firestore: { rules: readFileSync("firestore.rules", "utf8") },
});

afterEach(() => env.clearFirestore());

it("denies unauthenticated reads", async () => {
  const db = env.unauthenticatedContext().firestore();
  await assertFails(db.doc("tenants/t1/assets/a1").get());
});

it("denies changing a protected field", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.firestore().doc("users/u1").set({ role: "user", firstName: "A" });
  });
  const db = env.authenticatedContext("u1").firestore();
  await assertFails(db.doc("users/u1").update({ role: "admin" }));
  await assertSucceeds(db.doc("users/u1").update({ firstName: "B" }));
});
```

Seed fixtures with `withSecurityRulesDisabled`, never through the rules under test.
