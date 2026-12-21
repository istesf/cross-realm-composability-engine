# Cross-Realm Composability Engine

[![CI](https://github.com/istesf/cross-realm-composability-engine/actions/workflows/ci.yml/badge.svg)](https://github.com/istesf/cross-realm-composability-engine/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

Gnome Tavern Hackathon 2026 · Gno.land · testnet `onyx-1`

Repository: https://github.com/istesf/cross-realm-composability-engine

Gno gives developers a language for cross-realm calls (`cross(cur)`) and nothing else. Building a dApp
from foreign realms still means answering four questions by hand: which realms are compatible, how to
call them safely, what a boundary failure means, and how to prove that a composition did what it
claimed. This project closes that gap with a typed registry, a pure compatibility core, a composer that
verifies postconditions, and an off-chain linter that keeps code and manifests from drifting.

## Why this is not just a bridge

| Question | Answer in this repo |
| --- | --- |
| Which realms are compatible? | Typed manifests with capabilities, modes (`read`/`write`), semver rules and a pure `CheckAll` over many providers |
| How to call safely? | `Resolve` returns the latest active version of a capability from a registered manifest; requirement checking (`CheckAll`) is done by the composer against the resolved manifests; preflight rejects before any state change; `cur` token rules are enforced by the language and respected by helpers |
| What happens on a boundary error? | Expected failures are values (`Outcome` + closed `FailureCode` taxonomy). A violated postcondition is a panic: the whole transaction aborts, no half-mutated state survives |
| How to prove the composition worked? | Every step stores before/after snapshot hashes; `Verify` compares the full delta fingerprint; the receipt is sealed and appended to the registry |

## Packages

| Path | Kind | Purpose |
| --- | --- | --- |
| `gno.land/p/<ns>/xrealm` | pure package | types, manifest sealing, compatibility, snapshots, receipts, guards |
| `gno.land/r/<ns>/registry` | realm | append-only manifests, self-auth registration, deprecation, capability resolution, receipts, markdown render |
| `gno.land/r/<ns>/echo` | realm | provider v1.0.0 (`echo.bump`, `echo.count`) |
| `gno.land/r/<ns>/echov2` | realm | provider v1.2.0, same capabilities, newer minor version |
| `gno.land/r/<ns>/vault` | realm | provider v1.0.0 (`vault.deposit`, `vault.balance`) with preconditions |
| `gno.land/r/<ns>/demo` | realm | composer: resolve → check → probe → execute → verify → receipt |
| `gno.land/r/<ns>/liar` | realm | adversarial provider whose snapshot hides a write; used by the rollback test |
| `cmd/xrealm-lint` | Go CLI | manifest drift, forbidden comments, file/function budgets |

`<ns>` is the address-based namespace `g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w` (Gno.land currently
supports only address-based namespaces; named namespaces are not deployed yet).

## Security model

- Registration is self-authenticated: `Register` compares `cur.Previous().PkgPath()` with the manifest
  realm. A realm cannot publish a manifest for another realm. Tested in `r/tests/forgery_filetest.gno`.
- Manifests are immutable and append-only, with hard caps: 256 manifests total, 16 versions per realm,
  256 stored receipts, and the registry renders the latest 50. A new version is a new record;
  `Deprecate` only moves a version forward, there is no delete and no overwrite.
- Registration is idempotent by manifest hash; the same version with different content is rejected as
  `duplicate-version`. Canonical hashes escape `%`, `|` and `:` so fields cannot collide.
- Receipt IDs seal the whole visible record, including failure subject and detail, not just the code.
- Expected failures are values and do not revert state. Therefore the composer treats a failure after
  the first mutation as an invariant breach and panics, which aborts the whole transaction.
- A panic that crosses a realm boundary aborts the transaction; `defer/recover` cannot catch it.
  `revive` is used only in filetests. This is why the engine prevents errors before crossing instead of
  pretending to catch them on chain.
- The composer verifies two channels: the provider's `Snapshot` and its capability getter
  (`Count`/`Balance`), and requires both to agree with the registered manifest version. A provider that
  lies consistently across both channels is still possible: on-chain code cannot prove a foreign
  realm's writes, only constrain and cross-check its declarations. The README and receipts say
  "declared and cross-checked", not "cryptographically proven".
- `Snapshot` is a crossing call, so the VM cannot enforce read-only: a provider can mutate its own
  state inside it. The demo treats snapshots as declarations, and `Verify` fails closed when the
  before/after version or the delta does not match.
- The vault is a demo provider: it tracks a metric, not a bank balance, and does not accept payments.
  It enforces `amount > 0`, a single-deposit limit of 1,000,000 and an accumulator cap
  (`9007199254740991`) with checked addition: a deposit that would exceed the cap is rejected with
  `precondition-failed` instead of wrapping `int64`. `Bump` enforces the same counter cap. Every
  provider that publishes a write capability must use checked arithmetic: a wrapped counter would
  still attest a plausible delta, so saturation is part of the contract, not an optimization.
  Providers are permissionless by design: anyone can call `Bump`/`Deposit` directly, so their
  counters are public and not gated. Receipts attest only the composition that the composer
  executed; they are not a claim about who else changed the provider.
- A resolved manifest is a grant snapshot: it is valid inside the transaction that received it.
  A composer that defers execution must re-`Resolve` before committing; `AppendReceipt` re-checks
  deprecation as a backstop, but freshness between `Resolve` and execution is the composer's duty.
- The registry is bounded and fail-closed: 256 manifests, 16 versions per realm, 256 receipts, and at
  most 32 receipts per composer. When a limit is reached the registry rejects the write with
  `registry-full` instead of silently evicting older records. A receipt's steps must reference
  manifests already in the registry; the registry authenticates authorship and sealing, not the
  truth of the claimed composition, and the render marks receipts as composer-declared.
- `RegistryFull` has three reasons: manifest limit, per-realm version limit, per-composer receipt
  quota, and the global receipt window. There is no eviction path for manifests: a saturated
  manifest table stays saturated until the registry is redeployed; `Counts()` exposes current
  occupancy for monitoring.
- Provider registration is bounce-tolerant by design: `Publish` may be invoked by any caller, but
  the manifest content is fixed by the provider's code and idempotent by hash, so a third party can
  only trigger the same registration, not substitute one. There is no owner-only gate in front of
  `Publish`; there is no consent channel and no veto before registration, and `Deprecate` is
  post-fact and reachable only from the provider's own realm (no provider exports a `Deprecate`
  wrapper, so a version stays active until the realm is redeployed). The deploy script publishes
  providers before any other call so the registry slots are taken before a potential saturation
  attempt.
- Compatibility gate: `CheckAll`/`ResolveAll` validate the consumer and every provider, reject
  empty requirements (accept-by-default is not supported) and self-composition, deduplicate
  providers by realm, and evaluate requirements in canonical (name, mode, min-version) order so
  the reported failure code does not depend on input order; an incompatible refusal outranks a
  missing capability. `Deprecate` on the latest version makes `Resolve` fall back to the newest
  active older version (`r/tests/deprecate_filetest.gno`).
- Revive semantics: `revive(fn)` is available only in test/filetest mode and in GnoVM v1.9.0 it
  captures the cross-boundary panic without the transactional discard that the docs mark as a
  future release. The rollback filetest therefore proves the panic path and the absence of
  registry mutation in the test environment; the production abort is a VM guarantee, not a test
  artifact.
- `echov2` and `echo` expose write capabilities without an owner ACL: `Bump` is permissionless on
  purpose (a public counter, not an owned account), and there is no `Deprecate` wrapper in any
  provider realm. Consumers must treat `echo.count` as volatile data and use same-transaction
  before/after snapshots, never a cross-transaction read, as the basis for a decision.
- `MinVersion` is a strict lower bound: for `major >= 1`, a higher minor always satisfies, a lower
  minor never does, and an equal minor requires `patch >= minimum.patch`. For `major == 0`,
  `minor` must match exactly and `patch >= minimum.patch`.
- A passed step must carry different `Before` and `After` attestation hashes: a composition step
  that claims success while its snapshot fingerprint did not change is rejected as
  `receipt-invalid`. `Origin` is restricted to `[A-Za-z0-9:./_-]` characters, so receipt fields
  cannot carry markup or control characters into the render. A receipt always contains at least
  one step, including a failed one that records the rejecting step.
- `Resolve` returns the latest active (non-deprecated) version of a capability; if the newest version
  is deprecated, an older active version is returned instead of failing.
- `Origin` is classified: the composer records `user:<address>` or `realm:<pkgpath>`; legacy bare
  realm paths and `g1` addresses are still accepted for compatibility. The registry renders the
  full 64-hex receipt ID as the link target and lists every receipt when a 12-hex prefix matches
  more than one record.
- `guard.gno` helpers are for realm-to-realm composition, not user payments: `RequireOrigin` takes
  the live `cur` token, checks `IsCurrent()` before reading identity, validates the expected realm
  path, rejects ephemeral realms and compares `cur.Previous().PkgPath()`. `RequireOriginMust` and
  `RequireLiveTokenMust` panic on a non-OK outcome. Callers that need an `IsUserCall()` branch
  should not use these guards.
- Every realm checks its own identity before writing (`cur.IsCurrent()` and
  `cur.PkgPath() == string(realmPath)`), so a mechanical fork with a changed `gnomod.toml` fails
  early with a clear message instead of failing later at the registry gate. The demo render
  sanitizes its output and validates the receipt ID as 64 lowercase hex characters before printing
  it; an unexpected value is shown as `invalid`.
- Receipts are bounded: at most 32 steps, origin up to 180 bytes (a classified `user:`/`realm:`
  origin, or a bare realm path or `g1` address),
  failure subject/detail up to 128/256 bytes, and attestation hashes must be 64-character lowercase
  hex. A passed step must carry `Verified: true` and a non-empty `Expected` list of deltas, so the
  receipt states what was checked instead of only a status. `Seal` validates first and panics on an
  invalid receipt; `IsSealed` returns `false` for anything that does not validate.
- Snapshots are bounded: at most 64 metrics, metric keys up to 64 bytes. `Diff` treats a change in
  metric composition as a delta even when both values are zero, and rejects an `int64` overflow
  instead of wrapping; `Verify` rejects an empty expected-delta list, so an empty proof cannot pass.
  The demo clones every snapshot immediately after a cross-realm return.
- Manifests are bounded: at most 64 provided and 64 required capabilities, and requirement minimum
  versions must be non-negative. Realm paths are segment-validated: no empty, `.` or `..` segments,
  no trailing slash, up to 160 bytes. Canonical strings carry a format tag (`xrealm.manifest.v1`,
  `xrealm.receipt.v1`) so a future format change cannot silently re-hash old records. The identity
  of a manifest and a receipt is pinned by golden-hash tests, and a tamper matrix covers every
  canonical field of both. A passed receipt must carry at least one passed step.
- `IsSealed` is tamper-evidence, not authentication: it proves the content matches the seal, not who
  authored it. `Register` rejects an unsealed or re-sealed-after-edit manifest with
  `manifest-unsealed`; `Origin` and the attestation hashes are composer-declared; the registry
  authenticates the composer against `cur.Previous()`, and consumers must treat the rest as
  declarations.
- In the demo provider `liar`, `Snapshot` and `Balance` deliberately return a constant `0` while
  `Deposit` writes the hidden accumulator (that is the fixture's job: the composer must notice the
  missing delta and abort). `Deposit` still validates `amount > 0`, enforces the same single
  deposit and accumulator caps as `vault`, and rejects overflow; the reading channels stay
  dishonest on purpose so `rollback_filetest.gno` keeps proving the trap.
- Money sent with a transaction to a realm package address is not refundable: `Deposit` reads no
  coins and the package address has no key. Do not attach coins to calls on these demo realms.
  There is no banker/refund branch until a payment model exists (a v3 change).
- A failed receipt records the rejected attempt; a postcondition failure still panics and rolls the
  whole transaction back, so it leaves no receipt. The registry journal therefore shows rejections
  and successful compositions, not gas-griefed postcondition aborts. `ComposeWithLiar` aborts on
  purpose to demonstrate that atomic rollback; it is a fixture method, not a production entry.
- `demo.Render` shows the last passed receipt ID; `LastPassedReceipt()` and `LastRejectedReceipt()`
  expose the two channels separately, while `LastReceipt()` returns the last passed ID. Rejections
  never overwrite the passed pointer.
- `Compose*` rejects ephemeral callers (`MsgRun` scripts cannot compose): the previous realm must not
  be ephemeral. A filetest for the negative path is deferred (ephemeral callers can only be created
  by `MsgRun` on chain, not by a package filetest).
- `AppendReceipt` re-checks freshness: a step referencing a deprecated provider version is rejected
  with `deprecated`; a receipt never certifies a version that was deprecated before commit.
- `Render` receipt lookup requires at least 16 hex characters of the ID prefix; shorter prefixes are
  refused with an explicit message, and multiple matches list all candidates.
- `Verify` compares only the keys present in the declared before/after snapshots; a provider writing
  to an undeclared key is not observable by the composer. The demo closes this gap with a second
  channel (`Count`/`Balance`) and requires both to agree.

### Operations (`scripts/`)

`scripts/check.sh` (and `check.ps1`) runs the core tests, every realm package discovered under
`r/*/gnomod.toml`, every filetest one by one (at least 8 required), lint plus `gofmt`, and prints
the `contracts.json` sha256 before and after the run.

`scripts/deploy.sh` reads the deployment targets from `contracts.json`, re-runs the gate before
each `addpkg`/call, compares the sha256 of the source tree and the staged snapshot, refuses a
missing namespace account or a signing key that does not resolve to the namespace address, waits
for each broadcast transaction to appear with `success:true`, and aborts on any failed transaction
outcome. The key password is read once from stdin (`-insecure-password-stdin`). Environment:

| Variable | Default | Meaning |
| --- | --- | --- |
| `GNOKEY_KEY` | `hk` | local key name used for signing; must resolve to the namespace address |
| `GNO_CHAIN_ID` | `onyx-1` | chain id passed to `gnokey` |
| `GNO_RPC` | `https://rpc.onyx.testnets.gno.land:443` | node RPC endpoint |
| `GAS_FEE` | `80000ugnot` | gas fee; raise it when the network price grows |
| `GAS_WANTED` | `80000000` | gas limit; raise it with `-simulate` when a call grows |
| `DRY_RUN` | empty (`0`) | `1`, `true` or `yes` performs staging only; `0`, `false`, `no` or empty is live; anything else aborts |
| `SKIP_CHECKS` | empty | `1` skips the gate and requires `ALLOW_SKIP_CHECKS=1`; the warning is printed and recorded in the log |
| `ALLOW_SKIP_CHECKS` | empty | explicit confirmation for `SKIP_CHECKS=1` |

`GNOKEY_PASS` is not read from the environment (the scripts refuse if it is set), and `xtrace`
(`bash -x`) is refused as well because it would print the password; the key password is passed to
`gnokey` only through `-insecure-password-stdin`. `scripts/call.sh <pkgpath> <function> [-args
"a,b"]` accepts only packages listed in `contracts.json`, blocks registry-mutating functions,
rejects any argument other than `-args "..."` (no leading-dash injection), verifies the signer,
and waits for the transaction outcome by hash. `scripts/run_demo.sh -d` is the dry-run demo.

## Composition scenarios

1. `Compose(500)` — resolves `echo.bump` from `echov2` (1.2.0) and `vault.deposit` from `vault`
   (1.0.0), checks compatibility, snapshots both providers, executes both calls, verifies the exact
   delta (`echo.count +1`, `vault.deposited +amount`), seals a receipt with both snapshot hashes.
2. `ComposeIncompatible(1)` — consumer requires `echo.bump >= 2.0.0`; version check rejects before any
   mutation and records a failed receipt.
3. `ComposeMissingCapability(1)` — `vault.transfer` does not exist; resolution fails with
   `capability-missing` before any mutation.
4. `ComposeWithLiar(10)` — the provider writes but its snapshot reports no change; `Verify` fails,
   the composer panics, and the transaction rolls back. `rollback_filetest.gno` uses `revive`
   (test mode only) to capture the cross-realm panic, checks the `postcondition-failed` code, the
   `liar.deposited` metric by key, the `Reveal()` diagnostic getter, and that `registry.Counts()` and
   `demo.LastReceipt()` are unchanged. The on-chain abort itself is a GnoVM guarantee, evidenced by
   the aborted testnet transaction and the absent receipt; the filetest does not re-implement it.
   `partial_filetest.gno` covers the rejection path: a failed compose leaves provider counters
   unchanged and appends only the failed receipt.

## Run it

Requirements: `gno` v1.9.0, `gnokey` v1.9.0, Go 1.21+ (for the linter; CI reads the version from
`cmd/xrealm-lint/go.mod`).

```sh
gno test ./p/xrealm
gno test -run compose_filetest.gno ./r/tests
```

Full check (recommended; runs every filetest separately because `gno test ./...` cannot run several
filetests in one package):

```sh
./scripts/check.sh        # Linux / macOS
./scripts/check.ps1       # Windows PowerShell
```

Expected: `ok` for the core package, ten `ok` lines for the filetests, `xrealm-lint: ok`.

## Deployed on testnet

| Package | URL |
| --- | --- |
| core | https://latest.testnets.gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v3 |
| registry | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3 |
| echo | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echo/v3 |
| echov2 | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echov2/v3 |
| vault | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v3 |
| liar | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/liar/v3 |
| demo | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v3 |

Register providers by calling `Publish` on each provider, then call `Compose` on the composer. All
calls use chain `onyx-1` and `https://rpc.onyx.testnets.gno.land:443`.

The `/v3` packages are the audited and fixed version. The original v1 packages remain on chain,
immutable, as the audited baseline; every link above points to v3.

Live evidence:

- registry matrix: https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3
- successful receipt (2 steps, both passed):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3:3c3096b44c3ee4e4
- rejected receipt (version incompatible):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3:658883d472949bfc
- rejected receipt (missing capability):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v3:a0cf653f87704bef
- on-chain rollback: `ComposeWithLiar` panicked with `postcondition-failed` (`expected 1 changes,
  got 0`) and the transaction was aborted; no receipt was appended and the liar diagnostic getter
  stayed zero.

Failed receipts are intentional: they record the rejection scenarios (incompatible version, missing
capability) and prove that the composer stopped before the first mutation. The success path is the
receipt marked `passed` above.

## Engineering invariants

- Contracts first: manifests, requirement sets, `Outcome`/`FailureCode`, receipt schema, snapshot
  deltas; seams are expressed by types and tests, not comments.
- Narrow states: versions are integers, modes are enums, failures are a closed set, manifests can only
  move `active → deprecated`, receipts are sealed by hash.
- Automation: `xrealm-lint` fails CI on code/manifest drift, on any comment, on files > 400 lines and
  functions > 50 lines.
- Evidence: unit tests for the pure core, filetests for cross-realm flows, one adversarial provider,
  and on-chain receipts as the observable proof of each composition.
- Honesty: a panic across a realm boundary is transaction-fatal and cannot be recovered on chain; the
  engine is built around that fact instead of hiding it.

## Repository layout

```text
p/xrealm              pure compatibility core
r/registry            manifest registry + receipts
r/echo, r/echov2      echo providers v1.0.0 / v1.2.0
r/vault               vault provider
r/liar                adversarial provider for rollback tests
r/demo                composer
r/tests               filetests (run one file at a time)
cmd/xrealm-lint       drift and style linter
scripts               check and deploy runners
contracts.json        declared crossing surface per realm
```

## Continuous integration

Every push and pull request runs `.github/workflows/ci.yml`. The Linux job installs `gno` v1.9.0
from a SHA-pinned source checkout with a sha256-verified release binary and executes
`scripts/check.sh`: unit tests for `p/xrealm`, tests for each realm, every cross-realm filetest run
individually, and the `xrealm-lint` drift and budget gate. The Windows job installs the same gno
source and runs `scripts/check.ps1` on `windows-latest`, so the PowerShell gate is covered by CI
too. Both jobs checkout with `persist-credentials: false`.

## License

Apache License 2.0. See [LICENSE](LICENSE).
