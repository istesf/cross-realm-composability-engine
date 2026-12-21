#!/usr/bin/env bash
set -euo pipefail

NS="g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"
CHAIN="${GNO_CHAIN_ID:-onyx-1}"
RPC="${GNO_RPC:-https://rpc.onyx.testnets.gno.land:443}"
KEY="${GNOKEY_KEY:-hk}"
GAS_FEE="${GAS_FEE:-80000ugnot}"
GAS_WANTED="${GAS_WANTED:-80000000}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXPECTED_SIGNER="${NS}"
TX_ATTEMPTS="30"
TX_INTERVAL="2"

usage() {
	echo "usage: call.sh <pkgpath> <function> [-args \"a,b\"]" >&2
	exit 2
}

refuse_secret_environment() {
	if [[ -n "${GNOKEY_PASS:-}" ]]; then
		echo "GNOKEY_PASS must not be set in the environment; pipe the key password on stdin" >&2
		exit 1
	fi
	if [[ "$-" == *x* ]]; then
		echo "xtrace is enabled and would print the key password; run without -x" >&2
		exit 1
	fi
}

validate_target() {
	local pkg="$1"
	local function="$2"
	if [[ "${pkg}" != "gno.land/p/${NS}/xrealm/v3" && "${pkg}" != "gno.land/r/${NS}/"* ]]; then
		echo "call path must stay inside the namespace ${NS}: ${pkg}" >&2
		exit 1
	fi
	if [[ ! "${function}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
		echo "invalid function name: ${function}" >&2
		exit 1
	fi
	case "${function}" in
		Register|Deprecate|AppendReceipt)
			echo "function ${function} changes registry state and is not callable through call.sh" >&2
			exit 1
			;;
	esac
}

collect_arguments() {
	EXTRA=()
	while [[ $# -gt 0 ]]; do
		case "$1" in
			-args)
				if [[ $# -lt 2 ]]; then
					echo "-args requires a value" >&2
					exit 2
				fi
				EXTRA+=("-args" "$2")
				shift 2
				;;
			*)
				echo "unsupported argument: $1 (only -args \"...\" is allowed)" >&2
				exit 2
				;;
		esac
	done
}

require_declared_package() {
	local pkg="$1"
	local entries=()
	mapfile -t entries < <(grep -o '"module": *"[^"]*"' "${ROOT}/contracts.json" | sed 's/.*"\(gno\.land[^"]*\)"/\1/')
	if [ "${#entries[@]}" -lt 6 ]; then
		echo "contracts.json must list at least 6 modules, found ${#entries[@]}" >&2
		exit 1
	fi
	local module_path
	for module_path in "${entries[@]}"; do
		if [[ "${module_path}" == "${pkg}" ]]; then
			return 0
		fi
	done
	echo "package path is not declared in contracts.json: ${pkg}" >&2
	exit 1
}

require_namespace_signer() {
	local address
	address="$(gnokey list | sed -n "s/^[0-9]*\. ${KEY} .*addr: \([a-z0-9]*\).*/\1/p" | head -1)"
	if [[ "${address}" != "${EXPECTED_SIGNER}" ]]; then
		echo "key ${KEY} resolves to '${address}', expected the namespace address ${EXPECTED_SIGNER}" >&2
		exit 1
	fi
}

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

main() {
	refuse_secret_environment
	if [[ $# -lt 2 ]]; then
		usage
	fi
	local pkg="$1"
	local function="$2"
	shift 2
	validate_target "${pkg}" "${function}"
	collect_arguments "$@"
	if [[ -t 0 ]]; then
		echo "pipe the key password on stdin" >&2
		exit 1
	fi
	require_declared_package "${pkg}"
	require_namespace_signer
	if [[ "${SKIP_CHECKS:-}" != "1" ]]; then
		"$(dirname "$0")/check.sh"
	fi
	local password
	IFS= read -r password || true
	if [[ -z "${password}" ]]; then
		echo "empty key password on stdin" >&2
		exit 1
	fi
	local simulate=()
	if [[ "${DRY_RUN:-}" == "1" ]]; then
		simulate=(-simulate only)
	fi
	local output
	output="$(printf '%s\n' "${password}" | gnokey maketx call \
		-pkgpath "${pkg}" \
		-func "${function}" \
		-gas-fee "${GAS_FEE}" \
		-gas-wanted "${GAS_WANTED}" \
		-chainid "${CHAIN}" \
		-remote "${RPC}" \
		-broadcast \
		-insecure-password-stdin \
		"${simulate[@]+"${simulate[@]}"}" \
		"${KEY}" \
		"${EXTRA[@]+"${EXTRA[@]}"}" 2>&1)" || {
		printf '%s\n' "${output}" >&2
		echo "call failed: ${function} on ${pkg}" >&2
		exit 1
	}
	printf '%s\n' "${output}"
	if [[ "${DRY_RUN:-}" == "1" ]]; then
		echo "dry run: simulated ${function} on ${pkg}"
		return
	fi
	local hash
	hash="$(printf '%s\n' "${output}" | sed -n 's/^TX HASH:[[:space:]]*//p' | head -1)"
	if [[ -z "${hash}" ]]; then
		echo "no TX HASH in the output of ${function} on ${pkg}" >&2
		exit 1
	fi
	await_tx_outcome "${hash}"
}

main "$@"
