# Cross-Realm Composability Engine Audit Summary (1–17)

## Introduction

Seventeen audits were performed. The first (on `p/xrealm` v1) raised 149 IDs, of which 35 were confirmed and 12 MEDIUM, 0 Critical/High; the findings were fixed in v2. Audits 2–16 covered individual files (`manifest`, `receipt`, `snapshot`, `verify`, `compat`, `types`, `errors`, `guard`, `registry`, `text`, `render`, `demo`, `vault`, `liar`, `echov2`, `echo`), tests, the linter, deploy scripts and CI. Audit 17 closed the deferred items and added real golden-filetest verification.

In total the journals record 331 findings (plus the Info groups of audit 1): 2 Critical, 52 High, 60 Medium, 53 Low, 76 Info. The most severe problem surfaced in audit 17: the gate never executed the filetests, so their golden output had never been checked. Some findings are fixed locally and will ship in `/v3` (v1/v2 packages on testnet are immutable); others are covered by documentation or deferred as model limitations.

Below, ordered from most to least critical, each item in 4–6 words.

## Critical

1. Filetests never executed by gate
2. Ephemeral realm compositions allowed

## High

1. Tamper detection covers 3 fields
2. Origin not authenticated on append
3. Verify sees only declared keys
4. Receipts have no size limits
5. Capability limits not enforced
6. Satisfies patch gate at Major≥1
7. Realm paths accepted too loosely
8. No manifest integrity negative tests
9. Receipt golden ID not pinned
10. Out-of-range FailureCode in validators
11. Receipts not checked against providers
12. Manifest slots saturate without barrier
13. Realm path spoofed via Origin
14. Anonymous metric writes without payment
15. Degenerate rollback oracle Reveal
16. File-test channel was broken
17. Silent FIFO receipt eviction
18. originOf puts debug string
19. Invalid package name in filetests
20. Failed step required registration
21. Requirement not bound to provider
22. Self-composition passes the check
23. gnomod parser takes first module
24. isCrossing by name not type
25. contracts.json fail-open and duplicates
26. Linter skips filetest-only packages
27. Deploy bypasses QA gate
28. Unbounded call.sh argument pipeline
29. Secret in env, signer by name
30. pkgpath without /v2 accepted
31. Transaction outcome not checked
32. gno binary without sha256 check
33. Floating action tags in CI
34. Silent filetest skip in check.ps1
35. Windows path not covered by CI
36. Stale $LASTEXITCODE in check.ps1
37. TOCTOU check→stage→addpkg in deploy
38. stage() fail-open on copy
39. Logical transaction failures invisible
40. False qfile success on empty reply
41. Empty filetest glob never checked
42. Stale manifest entry in contracts.json
43. Literal realm module list in check
44. Filetest-only packages not inspected
45. Signer not matched to namespace
46. Manifest validity cache in registry
47. Single source of truth for admission
48. Type aliases and mutators without realm
49. Economic protection for Register missing
50. Repeated demo runs not idempotent
51. Signer ownership check for namespace
52. Wrong package format in r/tests

## Medium

1. Self-declared snapshots without cross-check
2. Snapshot and step version mismatch
3. Empty proof accepted by Verify
4. Seal misses Subject and Detail
5. Canonicalization not injective on fields
6. Stored markup injection in render
7. Capability name lacks charset filter
8. No limit on registry growth
9. Resolve gas tax scanning 256 records
10. Read-only snapshot not VM-enforced
11. BOM hides packages from linter
12. Deploy did not consume QA gate
13. Satisfies ignores Patch at Major
14. Missing per-composer receipt quota
15. Silent FIFO history eviction
16. Resolve picks maximum ignoring requirements
17. Receipts accepted without verification
18. Receipt buffer flood by quota
19. matchRequirement failure reason masked
20. Clone contract at realm boundary
21. Deploy lint gate: staged copy hash
22. Counter-signature of provider step
23. Providers without auth gate
24. Panic griefing after state mutations
25. Receipt history evicted from window
26. 16-version realm ceiling without rotation
27. Receipts evicted from 256 window
28. Lie exposure window before pinning
29. Gas limit: Ability to use max-steps
30. Self-requirement allowed in CheckAll
31. Implicit rights negotiation in registry
32. ComposeWithLiar panics on amount
33. ComposeIncompatible has no call limits
34. Snapshot metric caps without key cap
35. Duplicate FailureCode name no validator
36. Origin lacks user/realm classification
37. Public Compose calls unbounded
38. Relay call volume unbounded
39. No negative ephemeral-composition filetest
40. Deprecation lacks block height
41. Version lineage and manifest.Hash in receipt
42. No refusal counter for AppendReceipt
43. No reclaim and TTL for slots
44. Revision of manifest dates and versions
45. Version selection ignores requirements
46. Quadratic snapshot checks without caps
47. Delta overflow in int64 ring
48. Missing metric treated as zero
49. Verify accepted empty expected
50. Snapshot size limits missing
51. Counter-signature and SnapshotHash anchor
52. Outcome: Appended flag in AppendReceipt
53. Consumer records and Requires not published
54. Declared keys contract in manifest
55. vault.Deposit separable from coins
56. Provider trust via declaration hash
57. LIAR: hidden fixture state
58. Independent cross-attestation channel missing
59. Economic threshold and registration quotas
60. PkgPath leaked into failure Detail

## Low

1. Prefix-shadow of 12-char ID in render
2. Positional iota for persisted ints
3. Failure immutability on empty method set
4. No lint gate on staged copy
5. URL colon leak in displayText
6. Evolution traps: exact MinVersion
7. mgetOrigins: origin is plain string
8. No GnoVM migration docket
9. No manifest depth limit
10. Splitting large PRs by zone
11. Field caps and limits revision
12. Revision of manifest hash domain
13. Branch protection for main
14. Gas benchmark for linear registry scans
15. CI gas gate, Error in golden
16. Snapshot size boundary violation
17. Duplicate manifest check in same file
18. Repeated FindCapability in Resolve
19. Manifest without capability limit
20. Input without initiator control
21. Origin missing user:/realm: format
22. Rejection paths leave no trace
23. Rollback proof tautological by construction
24. Self-attestations without provider cross-check
25. Bounce-publish without provider consent
26. Public metric mutation without ACL
27. Echo counter stale across transactions
28. Fail-silent Publish in deploy script
29. Version not frozen at Resolve
30. Split-brain echo and echov2
31. Fail-open stdout error handling in scripts
32. Shared step slices in compose
33. r/tests state without isolation
34. Explicit step version requirement
35. Double version check in Verify
36. No format version field in Receipt
37. Appended field in Outcome AppendReceipt
38. Literal path in deploy script
39. Namespace override without validation
40. Demo call drift across scripts
41. No account balance check
42. Repeated call with same arguments
43. Long lines in golden filetests
44. SQLite lock: shared filetest store
45. No filetest filename validation
46. No negative test for missing keys
47. README promises closed post hoc
48. Asymmetric Origin caps 160/180
49. Sentinel checks for empty values
50. Weak Snapshot epoch validation
51. Duplicated logic in CheckAll and CheckRequirement
52. Scripts do not check gno program
53. Test helpers ship into production

## Info

1. INF-04 guard: dead code or API
2. INF-11 domain tags in hashText
3. INF-16..18: bench, consumers, migration
4. INFO-1 Verify: self-consistency only
5. INFO-2 FailureCode out of range
6. INFO-3 tautological rollback oracle
7. INFO-4 coverage: ephemeral, sub-identity, relay
8. INFO-5 Origin format and charset
9. XRM-05 format version in Receipt
10. XRM-06 sanitize instead of displayText
11. DEM-04 consumer records: Requires unpublished
12. DEM-06 Appended flag: evolution trap
13. DEM-07 snapshot contract in manifest
14. V-01 vault without coin binding
15. V-02 behavioral verification of providers
16. V-07 absolute metric values
17. V-09 independent source of origin
18. V-10 official sanitize needed
19. V-13 postcondition failure journal
20. V-14 gas-griefing watchpoint on graph
21. CORE-02 own whitelist in render
22. CORE-03 permanent registry exhaustion
23. CORE-04 version gate only on removal
24. ECHO-03 Publish fail-silent in script
25. ECHO-04 version not frozen
26. ECHO-05 split-brain echo and echov2
27. RBT-005 pin actions by SHA
28. RBT-006 read surface not declared
29. RBT-004 revive discard semantics unproven
30. ECH-001 registry limit siege
31. ECH-002 bounce-publish without consent
32. 3.7 fail-open for third-party composers
33. 3.8 mediation declarative in code
34. 3.9 ephemeral negative only on-chain
35. MJ-11 Failed publish outcome by value
36. MJ-16 no branch protection for main
37. MJ-19 competent liar: model limit
38. RD-07 script outside check processes
39. RD-04 gas at lower bound
40. RD-05 hidden script order dependency
41. CP-06 toolchain not pinned in CI
42. CP-08 check.ps1 defence mechanisms
43. DS-14 fees and balance not checked
44. DS-15 script header drift
45. DS-16 DRY_RUN covers part of stage
46. DS-17 env variables not documented
47. DS-18 p/xrealm outside manifest
48. DS-19 demo calls drift by zone
49. DS-20 node lag in wait_package
50. CS-05 zero asserts in r/*
51. XRE-016 guard.gno dead code
52. XRE-017 CheckAll carries no provenance
53. XRE-018 sealed ≠ attested
54. XRE-019 canonical without version tag
55. XRE-020 render CPU and pagination
56. XRE-021 gaps in canonicalization tests
57. XRM-06 URL colon leak in text
58. XRM-05 IDs from display strings
59. XRM-01 record size limits
60. XRM-02 silent FIFO buffer eviction
61. XRM-04 12-hex prefix links
62. DEM-01 public Compose* unbounded
63. DEM-02 unconditional lastReceipt overwrite
64. DEM-03 Origin without classification
65. DEM-05 no amount precondition
66. V-11 guard helpers never called
67. V-12 capacity and overflow barrier
68. LIAR-07 rollback oracle tautological
69. LIAR-08 write-only hidden unbounded
70. ECHO-01 public metric mutation
71. ECHO-02 counter stale across transactions
72. GRD-10 guards: dead code
73. RD-08 defence mechanisms preserved
74. CI-07 pipeline defence mechanisms
75. MJ-20 Publish failure breaks series
76. CS-09..12, DS-21, DS-22 thresholds and diagnostics
