# block-unsafe.ps1
# Reject destructive commands before they run. Reads the hook payload (JSON) from stdin.
# Wire to: PreToolUse on Bash / PowerShell. Optionally PostToolUse on Edit/Write to catch destructive edits.
#
# Exit codes:
#   0 = allow
#   2 = block (the stderr message is shown to the agent)

$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) {
        # No payload — let it pass.
        exit 0
    }

    $payload = $raw | ConvertFrom-Json
    $toolName = $payload.tool_name
    $toolInput = $payload.tool_input

    # Patterns we always block, regardless of which shell runs them.
    $forbidden = @(
        'rm\s+-rf\s+/',
        'rm\s+-rf\s+\.',
        'Remove-Item\s+.*-Recurse\s+.*-Force\s+.*[\\/]',
        'git\s+push\s+--force(\s|$)',
        'git\s+push\s+-f(\s|$)',
        'git\s+reset\s+--hard',
        'git\s+clean\s+-fd',
        'dotnet\s+ef\s+database\s+drop',
        'dotnet\s+ef\s+migrations\s+remove',
        'npm\s+publish',
        'dotnet\s+nuget\s+push',
        'Format-Volume',
        'Clear-RecycleBin',
        '>\s*(\.env|secrets\.json|appsettings\.Production\.json)',
        'Set-Content\s+.*(\.env|secrets\.json|appsettings\.Production\.json)'
    )

    $cmd = ''
    if ($toolName -in @('Bash', 'PowerShell')) {
        $cmd = [string]$toolInput.command
    } elseif ($toolName -in @('Edit', 'Write')) {
        $path = [string]$toolInput.file_path
        # Block edits to highly sensitive files.
        $blockedPaths = @('\.env$', 'secrets\.json$', 'appsettings\.Production\.json$', '\.pfx$', '\.bak$')
        foreach ($p in $blockedPaths) {
            if ($path -match $p) {
                [Console]::Error.WriteLine("[block-unsafe] Refusing to write to sensitive path: $path")
                exit 2
            }
        }
        exit 0
    } else {
        exit 0
    }

    foreach ($pattern in $forbidden) {
        if ($cmd -match $pattern) {
            [Console]::Error.WriteLine("[block-unsafe] Refusing destructive command (matched /$pattern/): $cmd")
            exit 2
        }
    }

    exit 0
}
catch {
    # Never break the agent on a hook crash — log and pass.
    [Console]::Error.WriteLine("[block-unsafe] hook error: $($_.Exception.Message)")
    exit 0
}
