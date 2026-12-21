#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

if [[ -n "${GNOKEY_PASS:-}" ]]; then
	echo "GNOKEY_PASS must not be set in the environment; pipe the key password on stdin" >&2
	exit 1
fi

gno test ./p/xrealm

shopt -s nullglob
realm_dirs=(r/*/gnomod.toml)
if [ "${#realm_dirs[@]}" -lt 7 ]; then
	echo "expected at least 7 realm packages, found ${#realm_dirs[@]}" >&2
	exit 1
fi
for module_file in "${realm_dirs[@]}"; do
	dir="$(dirname "${module_file}")"
	if [ "${dir}" = "r/tests" ]; then
		continue
	fi
	if ! grep -q "^module = \"gno.land/r/" "${module_file}"; then
		echo "realm package without a gno.land/r/ module line: ${module_file}" >&2
		exit 1
	fi
	if ! grep -rqs '^func Manifest()' "${dir}"; then
		echo "realm package without Manifest(): ${dir}" >&2
		exit 1
	fi
	gno test "./${dir}"
done

filetests=(r/tests/*_filetest.gno)
if [ "${#filetests[@]}" -lt 8 ]; then
	echo "expected at least 8 filetests, found ${#filetests[@]}" >&2
	exit 1
fi
for filetest in "${filetests[@]}"; do
	gno test -run ".*/$(basename "${filetest}")" ./r/tests
done

manifest_digest="$(sha256sum contracts.json | awk '{print $1}')"
echo "contracts.json sha256: ${manifest_digest}"

(cd cmd/xrealm-lint && go run . ../..)
if [ -n "$(cd cmd/xrealm-lint && gofmt -l .)" ]; then
	echo "cmd/xrealm-lint is not gofmt-clean" >&2
	exit 1
fi

if [ "$(sha256sum contracts.json | awk '{print $1}')" != "${manifest_digest}" ]; then
	echo "contracts.json changed during the check" >&2
	exit 1
fi
