# Demo script

Chain: `onyx-1` · RPC `https://rpc.onyx.testnets.gno.land:443` · namespace
`g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w`.

## 1. Local proof (2 commands)

```sh
gno test ./p/xrealm
gno test -run compose_filetest.gno ./r/tests
```

Expected: `ok` for the core, `ok` for the filetest. The filetest prints:

```text
passed
2
passed
2
700
version-incompatible
capability-missing
2
4
true
true
true
```

`passed` twice — two successful compositions; `2` steps each; counters reached 2 and 700; a version
mismatch and a missing capability were rejected before any mutation; the registry holds 2 manifests
and 4 receipts; the last receipt is findable by prefix; the before/after hashes differ.

## 2. Rollback proof

```sh
gno test -run rollback_filetest.gno ./r/tests
```

Expected:

```text
true
0
```

The adversarial `liar` provider writes state but reports an unchanged snapshot. `Verify` fails, the
composer panics, the boundary aborts the transaction, and `revive` observes the trap while the balance
stays at zero.

## 3. Lint

```sh
cd cmd/xrealm-lint && go run . ../..
```

Expected: `xrealm-lint: ok`. It fails on any comment in `.gno`, on files over 400 lines, on functions
over 50 lines, on a realm without `Manifest()`, and on code/manifest drift in `contracts.json`.

## 4. On-chain walkthrough

Registry page: `https://latest.testnets.gno.land/r/<ns>/registry/v3`

- Providers table: `echo` 1.0.0, `echov2` 1.2.0, `vault` 1.0.0 with capabilities and modes.
- Compositions table: successful receipts plus two rejected receipts with their failure codes.

Composer page: `https://latest.testnets.gno.land/r/<ns>/demo/v3`

Receipt page: `https://latest.testnets.gno.land/r/<ns>/registry/v3:<prefix>`

Manual calls:

```sh
gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v3 -func Compose -args 500 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk

gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v3 -func ComposeIncompatible -args 1 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk

gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v3 -func ComposeMissingCapability -args 1 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk
```

Read back without gas:

```sh
gnokey query vm/qrender -data "gno.land/r/<ns>/registry/v3:" \
  -remote https://rpc.onyx.testnets.gno.land:443
```

## 5. Video outline (4 minutes)

1. 0:00 — problem: `cross(cur)` exists, compatibility and proofs do not. Four questions.
2. 0:30 — pure core: manifest, capability, semver, closed failure taxonomy, snapshot delta.
3. 1:00 — registry page: providers, capabilities, self-auth registration, append-only versions.
4. 1:40 — `Compose(500)`: resolve → check → probe → execute → verify → receipt; show before/after
   hashes in the receipt page.
5. 2:30 — rejection: incompatible version and missing capability, no state change, failed receipts.
6. 3:10 — atomicity: `rollback_filetest.gno` with `liar`, balance stays zero.
7. 3:40 — `scripts/check.sh` green and `xrealm-lint: ok`; close with the four gaps closed.

## 6. Recording runbook

Prepare before recording:

- Close every window that shows internal files (`PLAN.md`, `WORKLOG.md`, `SUBMISSION.md`,
  `AUDIT-FIXES.md`, the audit PDF, the methodology file). Only the repo, terminal and browser.
- Browser tabs, in this order: registry v3, passed receipt, failed receipt (version), failed receipt
  (capability), composer v3.
- Terminal at the repo root, font 16+, `gno` in `PATH` (`C:\Users\r\bin` on Windows).
- 1080p, 30 fps, no notifications; speak over the actions, do not type long URLs live.

### Scene 1 — problem (0:00–0:25)

Show `README.md`, the "Why this is not just a bridge" table. Say: Gno has `cross(cur)` and nothing
else; a developer still has to discover compatible realms, preflight the call, handle boundary errors
and prove the result.

### Scene 2 — core and tests (0:25–1:00)

In the terminal:

```sh
gno test ./p/xrealm
```

Say: typed manifests with capabilities and modes, integer semver, a closed failure taxonomy, snapshot
deltas, receipts sealed by hash. Tests cover collisions, version mismatch, empty proofs, tampering.

### Scene 3 — registry (1:00–1:40)

Switch to the registry tab. Point at four providers: `echo` 1.0.0, `echov2` 1.2.0, `vault` 1.0.0,
`liar` 1.0.0. Say: each manifest is self-registered — `Register` compares `cur.Previous().PkgPath()`
with the declared realm, so no one can publish for another realm.

### Scene 4 — successful composition (1:40–2:25)

Open the passed receipt. Show two steps: `echov2` `echo.bump` 1.2.0 and `vault` `vault.deposit` 1.0.0,
both passed. Say: the composer resolved capabilities, checked semver and modes, snapshotted both
providers, executed, verified the two deltas against the capability getters, then sealed the receipt.
The receipt ID is the hash of the full record.

Optional live call (if comfortable on camera):

```sh
bash scripts/call.sh gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v3 Compose -args 500
```

Pipe the key password on stdin; `call.sh` checks the package against `contracts.json`, verifies
the signer, and waits for the transaction outcome before returning. Only `-args "..."` is
accepted as an extra argument.

### Scene 5 — rejections (2:25–3:00)

Open the two failed receipts. First: `version-incompatible` — consumer asked for `echo.bump >= 2.0.0`,
provider is 1.2.0. Second: `capability-missing` — `vault.transfer` does not exist. Say: both are
rejected before the first mutation, and the failed receipt is still recorded as evidence.

### Scene 6 — atomic rollback (3:00–3:30)

In the terminal:

```sh
gno test -run rollback_filetest.gno ./r/tests
```

Expected `true`, `0`. Say: the liar provider writes but reports an unchanged snapshot; `Verify` fails,
the composer panics, the realm boundary aborts the transaction, and the balance stays zero. On chain
the same call fails with `postcondition-failed: expected 1 changes, got 0`.

### Scene 7 — QA and close (3:30–4:00)

```sh
./scripts/check.sh
```

(or `./scripts/check.ps1` on Windows). Say: ten filetests, unit tests, every realm package and the
linter are green; the linter blocks code/manifest drift, comments, oversized functions and BOM
regressions. Close: four gaps closed — discovery, safe call, boundary errors, proof — deployed on
`onyx-1` under `/v3`.

