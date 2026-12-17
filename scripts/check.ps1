$ErrorActionPreference = "Stop"

& gno test ./p/xrealm
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

foreach ($realm in @("registry", "echo", "echov2", "vault", "demo", "liar")) {
	& gno test "./r/$realm"
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

foreach ($file in Get-ChildItem ./r/tests/*_filetest.gno) {
	& gno test -run $file.Name ./r/tests
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Push-Location ./cmd/xrealm-lint
& go run . ../..
$code = $LASTEXITCODE
Pop-Location
exit $code
