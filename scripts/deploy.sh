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

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

send() {
	printf '%s\n' "${GNOKEY_PASS}" | gnokey maketx "$@" -insecure-password-stdin
}

stage() {
	local source="$1"
	local name="$2"
	local target="${WORK}/${name}"
	mkdir -p "${target}"
	cp "${source}"/*.gno "${source}/gnomod.toml" "${target}/"
	rm -f "${target}"/*_test.gno
	printf '%s' "${target}"
}

deploy() {
	local source="$1"
	local path="$2"
	local name
	name="$(basename "${path}")"
	local staged
	staged="$(stage "${source}" "${name}")"
	echo "deploying ${path}"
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

deploy ./p/xrealm "gno.land/p/${NS}/xrealm"
deploy ./r/registry "gno.land/r/${NS}/registry"
deploy ./r/echo "gno.land/r/${NS}/echo"
deploy ./r/echov2 "gno.land/r/${NS}/echov2"
deploy ./r/vault "gno.land/r/${NS}/vault"
deploy ./r/liar "gno.land/r/${NS}/liar"
deploy ./r/demo "gno.land/r/${NS}/demo"

call "gno.land/r/${NS}/echo" Publish
call "gno.land/r/${NS}/echov2" Publish
call "gno.land/r/${NS}/vault" Publish
call "gno.land/r/${NS}/demo" Compose -args 500
call "gno.land/r/${NS}/demo" ComposeIncompatible -args 1
call "gno.land/r/${NS}/demo" ComposeMissingCapability -args 1
