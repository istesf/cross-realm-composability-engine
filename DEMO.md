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

Registry page: `https://latest.testnets.gno.land/r/<ns>/registry/v2`

- Providers table: `echo` 1.0.0, `echov2` 1.2.0, `vault` 1.0.0 with capabilities and modes.
- Compositions table: successful receipts plus two rejected receipts with their failure codes.

Composer page: `https://latest.testnets.gno.land/r/<ns>/demo/v2`

Receipt page: `https://latest.testnets.gno.land/r/<ns>/registry/v2:<prefix>`

Manual calls:

```sh
gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v2 -func Compose -args 500 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk

gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v2 -func ComposeIncompatible -args 1 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk

gnokey maketx call -pkgpath gno.land/r/<ns>/demo/v2 -func ComposeMissingCapability -args 1 \
  -gas-fee 80000ugnot -gas-wanted 80000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 -broadcast hk
```

Read back without gas:

```sh
gnokey query vm/qrender -data "gno.land/r/<ns>/registry/v2:" \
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
