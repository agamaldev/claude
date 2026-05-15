# format-code.ps1
# Format code that the agent just touched.
# Wire to: PostToolUse on Edit / Write.
#
# - .cs files                       -> dotnet format on the owning project
# - .ts / .html / .scss / .json    -> prettier on the file (frontend only)

$ErrorActionPreference = 'Continue'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }

    $payload = $raw | ConvertFrom-Json
    $path = [string]$payload.tool_input.file_path
    if ([string]::IsNullOrWhiteSpace($path)) { exit 0 }

    $ext = [System.IO.Path]::GetExtension($path).ToLowerInvariant()

    switch ($ext) {
        '.cs' {
            # Find the closest .csproj going up from the edited file.
            $dir = Split-Path -Parent $path
            while ($dir -and -not (Get-ChildItem -Path $dir -Filter '*.csproj' -File -ErrorAction SilentlyContinue)) {
                $dir = Split-Path -Parent $dir
            }
            if ($dir) {
                $csproj = (Get-ChildItem -Path $dir -Filter '*.csproj' -File | Select-Object -First 1).FullName
                # Run quietly; do not fail the agent turn on a format error.
                & dotnet format $csproj --include $path 2>&1 | Out-Null
            }
        }
        { $_ -in '.ts', '.html', '.scss', '.json' } {
            if ($path -like '*src/Frontend/healixacare-web/*') {
                Push-Location 'src/Frontend/healixacare-web'
                try {
                    & npx --no-install prettier --write $path 2>&1 | Out-Null
                } finally {
                    Pop-Location
                }
            }
        }
        default { }
    }

    exit 0
}
catch {
    [Console]::Error.WriteLine("[format-code] hook error: $($_.Exception.Message)")
    exit 0
}
