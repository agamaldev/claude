# lint-check.ps1
# Lint just-touched frontend files. Wire to: PostToolUse on Edit / Write.
#
# Skips silently if ng lint isn't configured. Reports errors via stderr but exits 0
# so the agent isn't blocked — the user sees the lint output and decides.

$ErrorActionPreference = 'Continue'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }

    $payload = $raw | ConvertFrom-Json
    $path = [string]$payload.tool_input.file_path
    if ([string]::IsNullOrWhiteSpace($path)) { exit 0 }

    if ($path -notlike '*src/Frontend/healixacare-web/*') { exit 0 }

    $ext = [System.IO.Path]::GetExtension($path).ToLowerInvariant()
    if ($ext -notin '.ts', '.html') { exit 0 }

    Push-Location 'src/Frontend/healixacare-web'
    try {
        $output = & npx --no-install ng lint --files $path 2>&1
        if ($LASTEXITCODE -ne 0) {
            [Console]::Error.WriteLine("[lint-check] issues in ${path}:")
            $output | ForEach-Object { [Console]::Error.WriteLine($_) }
        }
    }
    finally {
        Pop-Location
    }

    # Always exit 0 — we report, we don't block.
    exit 0
}
catch {
    [Console]::Error.WriteLine("[lint-check] hook error: $($_.Exception.Message)")
    exit 0
}
