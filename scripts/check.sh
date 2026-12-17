#!/usr/bin/env bash
set -euo pipefail

gno test ./p/xrealm

for realm in registry echo echov2 vault demo liar; do
	gno test "./r/${realm}"
done

for filetest in r/tests/*_filetest.gno; do
	gno test -run "$(basename "${filetest}")" ./r/tests
done

(cd cmd/xrealm-lint && go run . ../..)