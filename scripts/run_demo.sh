#!/usr/bin/env bash
set -euo pipefail

NS="g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"
CHAIN="${GNO_CHAIN_ID:-onyx-1}"
RPC="${GNO_RPC:-https://rpc.onyx.testnets.gno.land:443}"
KEY="${GNOKEY_KEY:-hk}"
GAS_FEE="${GAS_FEE:-80000ugnot}"
GAS_WANTED="${GAS_WANTED:-80000000}"
TX_ATTEMPTS="30"
TX_INTERVAL="2"

usage() {
	echo "usage: run_demo.sh [-d]   (-d: dry run, simulate only)" >&2
	exit 2
}

dry_run="0"
if [[ "${1:-}" == "-d" ]]; then
	dry_run="1"
fi

if [[ -n "${GNOKEY_PASS:-}" ]]; then
	echo "GNOKEY_PASS must not be set in the environment; pipe the key password on stdin" >&2
	exit 1
fi
if [[ ! "${KEY}" =~ ^[A-Za-z0-9_-]+$ ]]; then
	echo "GNOKEY_KEY must be a plain key name without leading dashes: ${KEY}" >&2
	exit 1
fi
if [[ -t 0 ]]; then
	echo "pipe the key password on stdin" >&2
	exit 1
fi
password=""
IFS= read -r password || true
if [[ -z "${password}" ]]; then
	echo "empty key password on stdin" >&2
	exit 1
fi
trap 'password=""' EXIT

signer="$(gnokey list | sed -n "s/^[0-9]*\. ${KEY} .*addr: \([a-z0-9]*\).*/\1/p" | head -1)"
if [[ "${signer}" != "${NS}" ]]; then
	echo "key ${KEY} resolves to '${signer}', expected the namespace address ${NS}" >&2
	exit 1
fi

encode_tx_hash() {
	printf '%s' "\"$1\"" | sed -e 's|%|%25|g' -e 's|/|%2F|g' -e 's|+|%2B|g' -e 's|=|%3D|g' -e 's|"|%22|g'
}

await_tx_outcome() {
	local hash="$1"
	local encoded answer attempt
	encoded="$(encode_tx_hash "${hash}")"
	for attempt in $(seq 1 "${TX_ATTEMPTS}"); do
		answer="$(curl -fsS "${RPC}/tx?hash=${encoded}" 2>/dev/null || true)"
		if [ -n "${answer}" ]; then
			if printf '%s' "${answer}" | grep -q 'success:true'; then
				echo "tx ${hash}: success"
				return 0
			fi
			printf '%s\n' "${answer}" | head -c 2000 >&2
			echo "tx ${hash}: failed" >&2
			return 1
		fi
		sleep "${TX_INTERVAL}"
	done
	echo "tx ${hash}: no result after $((TX_ATTEMPTS * TX_INTERVAL))s" >&2
	return 1
}

call() {
	local function="$1"
	shift
	local simulate=()
	if [[ "${dry_run}" == "1" ]]; then
		simulate=(-simulate only)
	fi
	echo "calling ${function}"
	local output
	output="$(printf '%s\n' "${password}" | gnokey maketx call \
		-pkgpath "gno.land/r/${NS}/demo/v3" \
		-func "${function}" \
		-gas-fee "${GAS_FEE}" \
		-gas-wanted "${GAS_WANTED}" \
		-chainid "${CHAIN}" \
		-remote "${RPC}" \
		-broadcast \
		-insecure-password-stdin \
		"${simulate[@]+"${simulate[@]}"}" \
		"${KEY}" \
		"$@" 2>&1)" || {
		printf '%s\n' "${output}" >&2
		echo "call failed: ${function}" >&2
		exit 1
	}
	printf '%s\n' "${output}"
	if [[ "${dry_run}" == "1" ]]; then
		return
	fi
	local hash
	hash="$(printf '%s\n' "${output}" | sed -n 's/^TX HASH:[[:space:]]*//p' | head -1)"
	if [[ -z "${hash}" ]]; then
		echo "no TX HASH in the output of ${function}" >&2
		exit 1
	fi
	await_tx_outcome "${hash}"
}

call Compose -args 500
call Compose -args 200
call ComposeIncompatible -args 1
call ComposeMissingCapability -args 1
call ComposeWithLiar -args 10
