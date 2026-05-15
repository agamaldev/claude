# Hooks

Project-local PowerShell scripts intended to run as Claude Code hooks. They are **NOT** wired into `.claude/settings.json` by default — you opt them in deliberately.

## Why opt-in

Hooks fire on every matching tool call. A bad hook (slow, network-bound, side-effecting) makes the agent feel laggy and can cause surprising failures mid-task. Read each script, run it once manually, and only then wire it up.

## How to opt in

Add a `hooks` block to your `.claude/settings.json` (or your personal `.claude/settings.local.json`). Example:

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/format-code.ps1" },
          { "type": "command", "command": "powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/lint-check.ps1" }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Bash|PowerShell",
        "hooks": [
          { "type": "command", "command": "powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/block-unsafe.ps1" }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          { "type": "command", "command": "powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/build-validate.ps1" }
        ]
      }
    ]
  }
}
```

## Scripts

| Script | Purpose | Wire to |
|---|---|---|
| `block-unsafe.ps1` | Reject destructive commands (rm -rf, force-push, `database drop`, edits to secrets). | `PreToolUse` on `Bash` and `PowerShell` |
| `format-code.ps1` | Run `dotnet format` on touched `.cs` files and `prettier` on touched `.ts/.html/.scss` files. | `PostToolUse` on `Edit` / `Write` |
| `lint-check.ps1` | Run `npx ng lint` if the touched file is under `src/Frontend/`. | `PostToolUse` on `Edit` / `Write` (TS/HTML) |
| `run-tests.ps1` | Run `dotnet test` filtered to the changed module's tests. | Manual or `Stop` |
| `build-validate.ps1` | Run `dotnet build HealixaCare.slnx`. Fails the turn on red. | `Stop` |

## Hook contract

- A hook prints to stdout/stderr and exits 0 (allow) or non-zero (block, with the message shown to the agent).
- Hooks must be **fast** (target < 2s for `PreToolUse`, < 10s for `PostToolUse`, < 60s for `Stop`).
- Hooks must be **idempotent** — they may run multiple times in a turn.
- Hooks **never** modify state outside the workspace.

## Testing a hook before wiring

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/hooks/build-validate.ps1
echo "Exit code: $LASTEXITCODE"
```
