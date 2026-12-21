#!/usr/bin/env bash
set -euo pipefail

NS="g1gch4p3elkr3e64mpnl3g5n8vuwn6kxm5gsql9w"
CHAIN="${GNO_CHAIN_ID:-onyx-1}"
RPC="${GNO_RPC:-https://rpc.onyx.testnets.gno.land:443}"
KEY="${GNOKEY_KEY:-hk}"
GAS_FEE="${GAS_FEE:-80000ugnot}"
GAS_WANTED="${GAS_WANTED:-80000000}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TX_ATTEMPTS="30"
TX_INTERVAL="2"
PACKAGES=(
	"./p/xrealm|gno.land/p/${NS}/xrealm/v3"
	"./r/registry|gno.land/r/${NS}/registry/v3"
	"./r/echo|gno.land/r/${NS}/echo/v3"
	"./r/echov2|gno.land/r/${NS}/echov2/v3"
	"./r/vault|gno.land/r/${NS}/vault/v3"
	"./r/liar|gno.land/r/${NS}/liar/v3"
	"./r/demo|gno.land/r/${NS}/demo/v3"
)

if [[ -n "${GNOKEY_PASS:-}" ]]; then
	echo "GNOKEY_PASS must not be set in the environment; pipe the key password on stdin" >&2
	exit 1
fi
if [[ ! "${KEY}" =~ ^[A-Za-z0-9_-]+$ ]]; then
	echo "GNOKEY_KEY must be a plain key name without leading dashes: ${KEY}" >&2
	exit 1
fi
if [[ "${SKIP_CHECKS:-}" != "" && "${SKIP_CHECKS}" != "0" && "${SKIP_CHECKS}" != "1" ]]; then
	echo "SKIP_CHECKS must be unset, 0 or 1" >&2
	exit 1
fi
if [[ "${SKIP_CHECKS:-}" == "1" && "${ALLOW_SKIP_CHECKS:-}" != "1" ]]; then
	echo "SKIP_CHECKS=1 requires ALLOW_SKIP_CHECKS=1" >&2
	exit 1
fi
dry_run="0"
case "${DRY_RUN:-}" in
	""|"0"|"false"|"no") dry_run="0" ;;
	"1"|"true"|"yes") dry_run="1" ;;
	*)
		echo "DRY_RUN must be one of: 1, true, yes, 0, false, no" >&2
		exit 1
		;;
esac
if [[ "${dry_run}" == "1" ]]; then
	echo "mode: dry run (no transaction is broadcast)"
else
	echo "mode: live (transactions are broadcast)"
fi
if [[ "${SKIP_CHECKS:-}" == "1" ]]; then
	echo "WARNING: quality gate skipped (SKIP_CHECKS=1, ALLOW_SKIP_CHECKS=1)" >&2
fi

password=""
if [[ "${dry_run}" != "1" ]]; then
	if [[ -t 0 ]]; then
		echo "pipe the key password on stdin" >&2
		exit 1
	fi
	IFS= read -r password || true
	if [[ -z "${password}" ]]; then
		echo "empty key password on stdin" >&2
		exit 1
	fi
	trap 'password=""' EXIT
fi

read_manifest() {
	local entries=()
	mapfile -t entries < <(grep -o '"module": *"[^"]*"' "${ROOT}/contracts.json" | sed 's/.*"\(gno\.land[^"]*\)"/\1/')
	if [ "${#entries[@]}" -lt 6 ]; then
		echo "contracts.json must list at least 6 modules, found ${#entries[@]}" >&2
		exit 1
	fi
	local module_path
	for module_path in "${entries[@]}"; do
		if [[ "${module_path}" != "gno.land/p/${NS}/xrealm/v3" && "${module_path}" != "gno.land/r/${NS}/"* ]]; then
			echo "unexpected module path in contracts.json: ${module_path}" >&2
			exit 1
		fi
	done
	MANIFEST_DIGEST="$(sha256sum "${ROOT}/contracts.json" | awk '{print $1}')"
	echo "contracts.json sha256: ${MANIFEST_DIGEST}"
}

assert_manifest_unchanged() {
	if [ "$(sha256sum "${ROOT}/contracts.json" | awk '{print $1}')" != "${MANIFEST_DIGEST}" ]; then
		echo "contracts.json changed during deploy" >&2
		exit 1
	fi
}

gate() {
	if [[ "${SKIP_CHECKS:-}" != "1" ]]; then
		"$(dirname "$0")/check.sh"
	fi
	assert_manifest_unchanged
	echo "gate re-checked: contracts.json sha256 ${MANIFEST_DIGEST}"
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

send() {
	local output hash
	output="$(printf '%s\n' "${password}" | gnokey maketx "$@" -insecure-password-stdin 2>&1)" || {
		printf '%s\n' "${output}" >&2
		echo "transaction failed: gnokey maketx $1" >&2
		exit 1
	}
	printf '%s\n' "${output}"
	hash="$(printf '%s\n' "${output}" | sed -n 's/^TX HASH:[[:space:]]*//p' | head -1)"
	if [[ -z "${hash}" ]]; then
		echo "no TX HASH in the output of gnokey maketx $1" >&2
		exit 1
	fi
	await_tx_outcome "${hash}"
}

stage() {
	local source="$1"
	local name="$2"
	local target="${WORK}/${name}"
	rm -rf "${target}"
	mkdir -p "${target}"
	local count
	count="$(find "${source}" -maxdepth 1 -name '*.gno' | wc -l)"
	if [ "${count}" -lt 1 ]; then
		echo "stage: no .gno files in ${source}" >&2
		exit 1
	fi
	find "${source}" -maxdepth 1 -name '*.gno' -exec cp {} "${target}/" \;
	cp "${source}/gnomod.toml" "${target}/gnomod.toml"
	find "${target}" -name '*_test.gno' -delete
	find "${target}" -name '*_filetest.gno' -delete
	printf '%s' "${target}"
}

snapshot_sha256() {
	local target="$1"
	(
		cd "${target}"
		find . -maxdepth 1 \( \( -type f -name '*.gno' ! -name '*_test.gno' ! -name '*_filetest.gno' \) -o -type f -name 'gnomod.toml' \) | sort | while read -r file; do
			sha256sum "${file}"
		done
	) | sha256sum | awk '{print $1}'
}

deploy() {
	local source="$1"
	local path="$2"
	if [[ "${dry_run}" != "1" && "${SKIP_CHECKS:-}" != "1" ]]; then
		gate
	fi
	local staged
	staged="$(stage "${source}" "$(printf '%s' "${path}" | tr '/' '_')")"
	local module
	module="$(sed -n 's/^module *= *"\(.*\)"/\1/p' "${staged}/gnomod.toml")"
	if [[ "${module}" != "${path}" ]]; then
		echo "module mismatch: ${staged}/gnomod.toml says '${module}', expected '${path}'" >&2
		exit 1
	fi
	if [[ "$(printf '%s\n' "${module}" | wc -l)" -ne 1 ]]; then
		echo "gnomod.toml of ${path} must declare exactly one module line" >&2
		exit 1
	fi
	local digest
	digest="$(snapshot_sha256 "${staged}")"
	if [[ "${dry_run}" == "1" || "${SKIP_CHECKS:-}" == "1" ]]; then
		if [[ "${SKIP_CHECKS:-}" == "1" ]]; then
			echo "deploying ${path} snapshot=${digest} unchecked reason=SKIP_CHECKS"
		else
			echo "deploying ${path} snapshot=${digest} (dry run)"
		fi
		if [[ "${dry_run}" != "1" ]]; then
			send addpkg -pkgpath "${path}" -pkgdir "${staged}" -gas-fee "${GAS_FEE}" -gas-wanted "${GAS_WANTED}" -chainid "${CHAIN}" -remote "${RPC}" -broadcast "${KEY}"
		fi
		return
	fi
	local source_digest
	source_digest="$(snapshot_sha256 "${source}")"
	if [[ "${source_digest}" != "${digest}" ]]; then
		echo "snapshot drift for ${path}: source changed after check" >&2
		exit 1
	fi
	echo "deploying ${path} snapshot=${digest} contracts=${MANIFEST_DIGEST}"
	send addpkg -pkgpath "${path}" -pkgdir "${staged}" -gas-fee "${GAS_FEE}" -gas-wanted "${GAS_WANTED}" -chainid "${CHAIN}" -remote "${RPC}" -broadcast "${KEY}"
}

wait_package() {
	local path="$1"
	local answer attempt
	for attempt in $(seq 1 "${TX_ATTEMPTS}"); do
		answer="$(gnokey query vm/qfile -data "${path}" -remote "${RPC}" 2>/dev/null || true)"
		if [[ -n "${answer}" ]]; then
			echo "enabled ${path}"
			return 0
		fi
		sleep "${TX_INTERVAL}"
	done
	echo "package not enabled after $((TX_ATTEMPTS * TX_INTERVAL))s: ${path}" >&2
	return 1
}

checked_call() {
	local path="$1"
	local function="$2"
	shift 2
	if [[ "${dry_run}" == "1" ]]; then
		echo "calling ${function} on ${path} (dry run)"
		return
	fi
	if [[ "${SKIP_CHECKS:-}" != "1" ]]; then
		gate
	fi
	echo "calling ${function} on ${path}"
	send call -pkgpath "${path}" -func "${function}" -gas-fee "${GAS_FEE}" -gas-wanted "${GAS_WANTED}" -chainid "${CHAIN}" -remote "${RPC}" -broadcast "${KEY}" "$@"
}

require_namespace_signer() {
	local address
	address="$(gnokey list | sed -n "s/^[0-9]*\. ${KEY} .*addr: \([a-z0-9]*\).*/\1/p" | head -1)"
	if [[ "${address}" != "${NS}" ]]; then
		echo "key ${KEY} resolves to '${address}', expected the namespace address ${NS}" >&2
		exit 1
	fi
}

require_live_preflight() {
	local account
	account="$(gnokey query "auth/accounts/${NS}" -remote "${RPC}" 2>/dev/null || true)"
	if [ -z "${account}" ]; then
		echo "cannot query the namespace account ${NS}" >&2
		exit 1
	fi
	require_namespace_signer
}

read_manifest
if [[ "${dry_run}" == "1" ]]; then
	echo "dry run: gate would run before every operation"
else
	if [[ "${SKIP_CHECKS:-}" != "1" ]]; then
		gate
	fi
	require_live_preflight
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"; password=""' EXIT

for entry in "${PACKAGES[@]}"; do
	deploy "${entry%%|*}" "${entry#*|}"
done

if [[ "${dry_run}" != "1" ]]; then
	for entry in "${PACKAGES[@]}"; do
		wait_package "${entry#*|}"
	done
	checked_call "gno.land/r/${NS}/echo/v3" Publish
	checked_call "gno.land/r/${NS}/echov2/v3" Publish
	checked_call "gno.land/r/${NS}/vault/v3" Publish
	checked_call "gno.land/r/${NS}/liar/v3" Publish
fi
checked_call "gno.land/r/${NS}/demo/v3" Compose -args 500
checked_call "gno.land/r/${NS}/demo/v3" Compose -args 200
checked_call "gno.land/r/${NS}/demo/v3" ComposeIncompatible -args 1
checked_call "gno.land/r/${NS}/demo/v3" ComposeMissingCapability -args 1

assert_manifest_unchanged
echo "deploy finished: contracts.json sha256 ${MANIFEST_DIGEST}"
