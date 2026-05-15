# run-tests.ps1
# Run dotnet test, optionally filtered to a single module.
# Intended for manual invocation or as a Stop hook on critical work.
#
# Usage:
#   .\\.claude\hooks\run-tests.ps1                 # all tests, non-integration
#   .\\.claude\hooks\run-tests.ps1 -Module Patients  # only tests under .../Modules/Patients
#   .\\.claude\hooks\run-tests.ps1 -All             # include integration

[CmdletBinding()]
param(
    [string]$Module = $null,
    [switch]$All
)

$ErrorActionPreference = 'Stop'

$testProject = 'tests/HealixaCare.Tests/HealixaCare.Tests.csproj'
if (-not (Test-Path $testProject)) {
    Write-Host "[run-tests] Test project not found at $testProject"
    exit 0
}

$filter = ''
if ($Module) {
    $filter = "FullyQualifiedName~Modules.$Module"
}
if (-not $All) {
    if ($filter) {
        $filter = "$filter&Category!=Integration"
    } else {
        $filter = "Category!=Integration"
    }
}

Write-Host "[run-tests] dotnet test $testProject $(if($filter){"--filter `"$filter`""})"
if ($filter) {
    & dotnet test $testProject --filter $filter --nologo
} else {
    & dotnet test $testProject --nologo
}

exit $LASTEXITCODE
