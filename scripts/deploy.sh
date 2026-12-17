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

if [[ "${SKIP_CHECKS:-}" != "1" ]]; then
	"$(dirname "$0")/check.sh"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

send() {
	printf '%s\n' "${GNOKEY_PASS}" | gnokey maketx "$@" -insecure-password-stdin
}

stage() {
	local source="$1"
	local name="$2"
	local target="${WORK}/${name}"
	rm -rf "${target}"
	mkdir -p "${target}"
	cp "${source}"/*.gno "${source}/gnomod.toml" "${target}/"
	rm -f "${target}"/*_test.gno "${target}"/*_filetest.gno
	printf '%s' "${target}"
}

deploy() {
	local source="$1"
	local path="$2"
	local name
	name="$(printf '%s' "${path}" | tr '/' '_')"
	local staged
	staged="$(stage "${source}" "${name}")"
	module="$(tr -d '\357\273\277' < "${staged}/gnomod.toml" | sed -n 's/^module *= *"\(.*\)"/\1/p')"
	if [[ "${module}" != "${path}" ]]; then
		echo "module mismatch: ${staged}/gnomod.toml says '${module}', expected '${path}'" >&2
		exit 1
	fi
	echo "deploying ${path}"
	if [[ "${DRY_RUN:-}" == "1" ]]; then
		echo "dry run: staged ${staged}"
		return
	fi
	send addpkg \
		-pkgpath "${path}" \
		-pkgdir "${staged}" \
		-gas-fee "${GAS_FEE}" \
		-gas-wanted "${GAS_WANTED}" \
		-chainid "${CHAIN}" \
		-remote "${RPC}" \
		-broadcast \
		"${KEY}"
}

call() {
	local path="$1"
	local function="$2"
	shift 2
	echo "calling ${function} on ${path}"
	if [[ "${DRY_RUN:-}" == "1" ]]; then
		echo "dry run: skipped call"
		return
	fi
	send call \
		-pkgpath "${path}" \
		-func "${function}" \
		-gas-fee "${GAS_FEE}" \
		-gas-wanted "${GAS_WANTED}" \
		-chainid "${CHAIN}" \
		-remote "${RPC}" \
		-broadcast \
		"${KEY}" \
		"$@"
}

wait_package() {
	local path="$1"
	local attempt
	for attempt in $(seq 1 30); do
		if gnokey query vm/qfile -data "${path}" -remote "${RPC}" >/dev/null 2>&1; then
			echo "enabled ${path}"
			return 0
		fi
		sleep 2
	done
	echo "package not enabled after 60s: ${path}" >&2
	return 1
}

deploy ./p/xrealm "gno.land/p/${NS}/xrealm/v2"
deploy ./r/registry "gno.land/r/${NS}/registry/v2"
deploy ./r/echo "gno.land/r/${NS}/echo/v2"
deploy ./r/echov2 "gno.land/r/${NS}/echov2/v2"
deploy ./r/vault "gno.land/r/${NS}/vault/v2"
deploy ./r/liar "gno.land/r/${NS}/liar/v2"
deploy ./r/demo "gno.land/r/${NS}/demo/v2"

if [[ "${DRY_RUN:-}" != "1" ]]; then
	wait_package "gno.land/p/${NS}/xrealm/v2"
	wait_package "gno.land/r/${NS}/registry/v2"
	wait_package "gno.land/r/${NS}/echo/v2"
	wait_package "gno.land/r/${NS}/echov2/v2"
	wait_package "gno.land/r/${NS}/vault/v2"
	wait_package "gno.land/r/${NS}/liar/v2"
	wait_package "gno.land/r/${NS}/demo/v2"
fi

call "gno.land/r/${NS}/echo/v2" Publish
call "gno.land/r/${NS}/echov2/v2" Publish
call "gno.land/r/${NS}/vault/v2" Publish
call "gno.land/r/${NS}/liar/v2" Publish
call "gno.land/r/${NS}/demo/v2" Compose -args 500
call "gno.land/r/${NS}/demo/v2" Compose -args 200
call "gno.land/r/${NS}/demo/v2" ComposeIncompatible -args 1
call "gno.land/r/${NS}/demo/v2" ComposeMissingCapability -args 1
