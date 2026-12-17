#!/usr/bin/env bash
set -euo pipefail

NS="g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"
CHAIN="onyx-1"
RPC="https://rpc.onyx.testnets.gno.land:443"
KEY="${GNOKEY_KEY:-hk}"
GAS_FEE="80000ugnot"
GAS_WANTED="80000000"

if [[ $# -lt 2 ]]; then
	echo "usage: call.sh <realm-name> <function> [args...]" >&2
	exit 1
fi

REALM="$1"
FUNCTION="$2"
shift 2

if [[ -z "${GNOKEY_PASS:-}" ]]; then
	echo "GNOKEY_PASS is required" >&2
	exit 1
fi

printf '%s\n' "${GNOKEY_PASS}" | gnokey maketx call \
	-pkgpath "gno.land/r/${NS}/${REALM}" \
	-func "${FUNCTION}" \
	-gas-fee "${GAS_FEE}" \
	-gas-wanted "${GAS_WANTED}" \
	-chainid "${CHAIN}" \
	-remote "${RPC}" \
	-broadcast \
	-insecure-password-stdin \
	"${KEY}" \
	"$@"
