#!/usr/bin/env bash
set -euo pipefail

NS="g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"
CHAIN="onyx-1"
RPC="https://rpc.onyx.testnets.gno.land:443"
KEY="${GNOKEY_KEY:-hk}"
GAS_FEE="80000ugnot"
GAS_WANTED="80000000"

if [[ -z "${GNOKEY_PASS:-}" ]]; then
	echo "GNOKEY_PASS is required" >&2
	exit 1
fi

call() {
	local function="$1"
	shift
	echo "calling ${function}"
	printf '%s\n' "${GNOKEY_PASS}" | gnokey maketx call \
		-pkgpath "gno.land/r/${NS}/demo/v2" \
		-func "${function}" \
		-gas-fee "${GAS_FEE}" \
		-gas-wanted "${GAS_WANTED}" \
		-chainid "${CHAIN}" \
		-remote "${RPC}" \
		-broadcast \
		-insecure-password-stdin \
		"${KEY}" \
		"$@"
}

call Compose -args 500
call Compose -args 200
call ComposeIncompatible -args 1
call ComposeMissingCapability -args 1
call ComposeWithLiar -args 10
