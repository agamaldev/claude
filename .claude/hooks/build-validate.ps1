# build-validate.ps1
# Validate the solution builds. Intended for a Stop hook.
#
# Exits non-zero on build failure so the agent can be re-prompted to fix.

$ErrorActionPreference = 'Continue'

if (-not (Test-Path 'HealixaCare.slnx')) {
    Write-Host "[build-validate] HealixaCare.slnx not found — skipping."
    exit 0
}

Write-Host "[build-validate] dotnet build HealixaCare.slnx --nologo --verbosity quiet"
$output = & dotnet build 'HealixaCare.slnx' --nologo --verbosity quiet 2>&1
$code = $LASTEXITCODE

if ($code -ne 0) {
    [Console]::Error.WriteLine("[build-validate] BUILD FAILED (exit $code):")
    $output | ForEach-Object { [Console]::Error.WriteLine($_) }
    exit $code
}

Write-Host "[build-validate] build OK"
exit 0
