---
name: secret-detector-patterns
description: Rules for masking secrets in a streamed terminal or log output before it reaches a client — ANSI-preserving parser split, masking rules, detector composition, dynamic secret-map reload, false-positive / false-negative tuning and tests. Use when modifying the output filter, adding a detector, or debugging a leaked or over-masked secret.
---

# Secret detector patterns

The service masks secrets in the output stream (shell / PTY / log) before the bytes reach the
client. This skill holds the rules; code shapes, test cases and the detector catalogue are in
[examples.md](examples.md). Record this repo's filter file and test file paths here on install:
filter `<path/to/filter>`, tests `<path/to/filter_test>`.

## The contract

- **Every byte** sent from the producer to the client passes through the filter. Any code path that
  writes to the client connection directly is a leak.
- A detected secret is replaced with a fixed mask that keeps only the tail visible (`****6789`).
- **ANSI escape sequences pass through untouched.** A mask landing inside a control sequence
  corrupts the stream.
- Only the plain-text runs between escape sequences are fed to the detector.

## Parser split (non-negotiable)

The filter splits the stream into:
1. **Escape sequences** (`ESC [` CSI, `ESC ]` OSC, `ESC P` DCS, …): passed through untouched.
2. **Plain-text runs** between them: fed to the detector.

The parser is a state machine that buffers a sequence split across two frames until its terminator.

## Masking rules

- Replace the full matched span with the mask; never partial.
- Preserve mask length in characters, not bytes.
- Never cross an escape-sequence boundary. A secret that straddles a colour change is masked in each
  plain-text segment separately.
- Emit at run end (newline or flush threshold), not per byte.

## Composition

- One shared matcher per server, composing a maintained secret-detector library (e.g.
  `octarinesec/secret-detector` via its default scanner) with a map of the user's own known secret
  values.
- The user secret map lives on tmpfs (e.g. `/dev/shm/...`), never on swap-backed or persistent disk,
  and never survives a container restart.
- Reload on a timer and on an explicit refresh endpoint.
- Guard the map with a read/write lock: concurrent reads while matching, exclusive write on reload.

## SGR hazard

SGR parameters (`ESC [ 38 ; 5 ; 123 m`) look like numeric or high-entropy strings. The parser
guarantees the detector never sees them. Every new filter path must preserve this invariant.

## Detector tuning

**Over-masking (false positives)**: hex strings that are hashes (git SHA, MD5); long base64 in CI
output; base64 in OSC 52 clipboard payloads; the product's own tokens. Prefer context-gated detectors
(require `AWS_ACCESS_KEY_ID=` before the pattern fires).

**Under-masking (false negatives)**: secrets split across lines; secrets inside escaped JSON; new
provider formats. Update the detector dependency periodically.

Every new detector gets tests: one "detects and masks", one "preserves ANSI around the masked
region", and one "innocent-looking text is not flagged".

## Output that is never masked

- SGR colour codes, cursor control, bracketed-paste markers.
- OSC 8 hyperlink URLs; OSC 10/11/12 colour queries and responses.
- OSC 52 clipboard payloads (pass-through unless a privacy policy says otherwise).
- Terminal identity responses (DA1, XTVERSION).

If the detector ever fires on one of these, the parser handed it the wrong bytes: fix the parser,
not the detector.

## Performance

- The filter is on the hot path (every byte to the client).
- Scan on run boundaries, never per byte; fast-path chunks that contain no escape byte.
- Streaming build logs can make the filter the bottleneck: profile before adding detectors.

## What to NEVER do

- Bypass the filter.
- Mask bytes inside an escape sequence.
- Add a detector without positive and false-positive test cases.
- Drop bytes the detector trips on: always mask, never drop.
- Log the unmasked run, even for debugging.
- Persist secrets outside tmpfs.
- Put a real secret in a test case; use providers' documented example values.

