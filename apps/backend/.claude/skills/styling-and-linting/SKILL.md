---
name: styling-and-linting
description: TypeScript style and the ESLint rules for the Team Notes Cloud Functions - the repo's ESLint config (flat eslint.config.* or legacy .eslintrc.* with the Google preset), formatting, imports, naming, and the non-auto-fixable rules (require-jsdoc / valid-jsdoc on legacy configs, no-unused-expressions, parserOptions.project). Use when writing or reviewing TypeScript under functions/, before a deploy, or when lint fails.
user-invocable: false
---

# Styling and linting (TypeScript)

Read the repo's ESLint config first: a flat `eslint.config.*` or a legacy `.eslintrc.*`. It is
the source of truth and wins over the defaults below. ESLint 9 made flat config the default and
deprecated `.eslintrc.*`; ESLint 10 reads only flat config.

The defaults below are the Google preset (`eslint-config-google`) that legacy configs in these
backends extend. A flat config usually sets its own formatting (`@stylistic` rules); follow it.
Lint blocks a deploy only when `firebase.json` `predeploy` runs it; otherwise run it yourself
before deploying.

## Formatting (Google preset defaults; auto-fixable, but write it right the first time)
| Rule | Standard |
|---|---|
| Indent | 2 spaces, never tabs or 4 |
| Quotes | double `"` |
| Semicolons | always |
| Object curly spacing | none: `{onCall}`, not `{ onCall }` |
| Trailing commas | on every multiline object, array, parameter and argument list |
| Line length | the repo's `max-len` (commonly 160 in these backends; the Google preset default is 80). Treat it as a ceiling; break at argument boundaries well before it |
| Blank lines | at most 2 consecutive; no trailing whitespace |
| Operator line breaks | `?`, `:`, `&&`, `+` at the END of the wrapped line (`operator-linebreak`) |
| Linebreaks | LF in the repo; CRLF errors on a Windows checkout are local noise |
| Variables | `const` by default, `let` when reassigned, never `var` |
| Modules | ESM `import`/`export` only |
| `any` | a smell: use `z.infer<typeof schema>` or an explicit interface |

```diff
-import { onCall, HttpsError } from "firebase-functions/https";
+import {onCall, HttpsError} from "firebase-functions/https";
-const data = { name: 'x', id: id }
+const data = {name: "x", id: id};
```

## Naming
Files `snake_case.ts`. Classes, interfaces, types, enums `PascalCase` (no `I` prefix).
Functions/variables `camelCase`. True constants `UPPER_SNAKE_CASE`.

## Import order
1. Node / npm packages (`zod`, `firebase-admin/*`, `firebase-functions/*`).
2. Project imports (helpers, schemas), then constants.

`firebase-admin` through its modular entry points (`firebase-admin/app`, `/firestore`, `/auth`,
`/storage`, `/functions`). firebase-admin 14 removed the namespaced API
(`import * as admin from "firebase-admin"`, `admin.firestore()`).

## Non-auto-fixable rules (these break deploys)
`eslint --fix` (and a format-on-save hook) does NOT fix these. They surface only when
`npm run lint` runs.

### require-jsdoc + valid-jsdoc (Google preset, legacy config only)
ESLint 9 removed both rules, so they exist only on ESLint 8 and older with a legacy config. A flat
config has no JSDoc requirement unless it adds a JSDoc plugin. When the config has them on (the
Google preset does; check the config), JSDoc is required on:
top-level `function` declarations, classes, class methods (also private), and arrow functions
or function expressions bound to a name at module scope or as an object/class property.
Inline callbacks (`.map((x) => x * 2)`) are exempt.

`valid-jsdoc` then requires an `@param {Type} name` line for every parameter, in order, and
`@return {Type}` for every non-void return (`{Promise<Type>}` for async functions that return a
value). A one-line `/** Summary. */` on a function with parameters FAILS.

```ts
/**
 * Why this exists, in one sentence (the signature already says what).
 * @param {string} workspaceId The workspace whose subscription is read.
 * @param {Object} options Lookup options (see the TS signature).
 * @return {Promise<Object>} The active subscription mirror.
 */
export async function fetchSubscription(
  workspaceId: string,
  options: LookupOptions,
): Promise<Subscription> {
  // ...
}
```
- The JSDoc parser (Doctrine) rejects TS record types with semicolons: `{{a: string; b: number}}`
  fails. Use `{Object}`, `{Record<string, unknown>}`, `{Array<string>}`, `{Array<Object>}`. The TS
  signature carries the exact type.
- Exempt paths are whatever `overrides` / `ignorePatterns` in the ESLint config say (typically
  tests, sometimes scripts). Everything else needs JSDoc.
- Never silence with `// eslint-disable-next-line require-jsdoc` without the owner's explicit OK.

### @typescript-eslint/no-unused-expressions
A bare reference statement fails. Use `void x;` if a reference is intentional.

### parserOptions.project errors
When the config is type-aware (`parserOptions.project` or `projectService`), the typed parser
refuses files not in a tsconfig. New root config files (`vitest.config.ts`, `vite.config.ts`) go
in the ESLint ignores (`ignorePatterns` in a legacy config, `ignores` / `globalIgnores` in a flat
one); do not add them to the build tsconfig.

## Verify
```bash
npm --prefix functions/ run lint            # what predeploy runs, if it lints
npx --prefix functions/ eslint --fix .      # mechanical fixes only
npm --prefix functions/ run build
```
Run lint and tests before any commit that touches backend source. A pre-push git hook
(`.githooks/pre-push`, enabled with `git config core.hooksPath .githooks`) and an after-edit lint
hook are good second nets; neither replaces writing it right.

## Fresh backend without an ESLint config
Add a flat `eslint.config.mjs`: `@eslint/js` recommended, `typescript-eslint` recommended on
`*.ts` (TypeScript only), and `@stylistic` formatting rules set to the table above. Do not extend
`eslint-config-google`: its last release is 0.14.0 (2019) and it sets `require-jsdoc` /
`valid-jsdoc`, so ESLint 9 and newer refuse to load it.

## Scope
These rules are for the TypeScript backend only. A Dart/Flutter client follows its own analyzer
rules; do not copy TS conventions there.

## Related skills
`backend-styling` (structure and callable shape), `exception-handling`.
