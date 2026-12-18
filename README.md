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
| How to call safely? | `Resolve` only returns versions that satisfy declared requirements; preflight rejects before any state change; `cur` token rules are enforced by the language and respected by helpers |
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
  It enforces `amount > 0` and a single-deposit limit.

## Composition scenarios

1. `Compose(500)` — resolves `echo.bump` from `echov2` (1.2.0) and `vault.deposit` from `vault`
   (1.0.0), checks compatibility, snapshots both providers, executes both calls, verifies the exact
   delta (`echo.count +1`, `vault.deposited +amount`), seals a receipt with both snapshot hashes.
2. `ComposeIncompatible(1)` — consumer requires `echo.bump >= 2.0.0`; version check rejects before any
   mutation and records a failed receipt.
3. `ComposeMissingCapability(1)` — `vault.transfer` does not exist; resolution fails with
   `capability-missing` before any mutation.
4. `ComposeWithLiar(10)` — the provider writes but its snapshot reports no change; `Verify` fails,
   the composer panics, and the transaction rolls back. `rollback_filetest.gno` proves the balance is
   still zero after the trap.

## Run it

Requirements: `gno` v1.9.0, `gnokey` v1.9.0, Go 1.21+ (for the linter).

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

Expected: `ok` for the core package, four `ok` lines for the filetests, `xrealm-lint: ok`.

## Deployed on testnet

| Package | URL |
| --- | --- |
| core | https://latest.testnets.gno.land/p/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/xrealm/v2 |
| registry | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2 |
| echo | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echo/v2 |
| echov2 | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/echov2/v2 |
| vault | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/vault/v2 |
| liar | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/liar/v2 |
| demo | https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/demo/v2 |

Register providers by calling `Publish` on each provider, then call `Compose` on the composer. All
calls use chain `onyx-1` and `https://rpc.onyx.testnets.gno.land:443`.

The `/v2` packages are the audited and fixed version. The original v1 packages remain on chain,
immutable, as the audited baseline; every link above points to v2.

Live evidence:

- registry matrix: https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2
- successful receipt (2 steps, both passed):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2:2ff81d72a6b8
- rejected receipt (version incompatible):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2:67dc334e42d9
- rejected receipt (missing capability):
  https://latest.testnets.gno.land/r/g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w/registry/v2:762aefdd4161
- on-chain rollback: `ComposeWithLiar` panicked with `postcondition-failed` (`expected 1 changes,
  got 0`) and the transaction was aborted; no receipt was appended and the liar balance stayed zero.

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

Every push and pull request runs `.github/workflows/ci.yml`, which installs `gno` v1.9.0 and executes
`scripts/check.sh`: unit tests for `p/xrealm`, tests for each realm, every cross-realm filetest run
individually, and the `xrealm-lint` drift and budget gate.

## License

Apache License 2.0. See [LICENSE](LICENSE).
