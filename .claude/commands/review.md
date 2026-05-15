---
description: Review the current branch (or a specific file/PR) against all HealixaCare rules. Reports findings, doesn't apply fixes.
argument-hint: [file-path | --branch | --staged]
allowed-tools: Read, Glob, Grep, Bash(git diff:*), Bash(git status:*), Bash(git log:*)
---

# /review

Read-only review of code against the HealixaCare rule set.

## Inputs

- No args → review staged + unstaged changes (`git diff`).
- `--branch` → review every change vs. `main` (`git diff main...HEAD`).
- `--staged` → only staged.
- `<file-path>` → review that single file as-is.

## Steps

1. **Collect the diff or files** based on input.
2. **For each changed file**, decide the rule set that applies:
   - `*.cs` under `src/Modules/<Module>/Features/` → [vertical-slice.md](../rules/vertical-slice.md), [coding-standards.md](../rules/coding-standards.md), [api-conventions.md](../rules/api-conventions.md), [security.md](../rules/security.md), [testing.md](../rules/testing.md).
   - `*.cs` under `Shared/Entities/` → [coding-standards.md](../rules/coding-standards.md), [sql-optimization.md](../rules/sql-optimization.md).
   - `*.cs` under `Shared/Data/` or `Migrations/` → [sql-optimization.md](../rules/sql-optimization.md), [modular-monolith.md](../rules/modular-monolith.md).
   - `*.ts` / `*.html` / `*.scss` under `src/Frontend/` → [angular-standards.md](../rules/angular-standards.md), [security.md](../rules/security.md).
3. **Report findings** in this format:

```
## File: <path>

### Critical
- <rule>:<section> — <issue> — <line>

### Important
- ...

### Suggested
- ...
```

4. **End with a verdict**: `READY TO MERGE` / `NEEDS WORK` / `BLOCK (security)`.

## Don't

- Don't apply fixes — this is read-only review.
- Don't repeat rule text verbatim; cite section number.
- Don't comment on style if `dotnet format` would handle it.
- Don't introduce subjective "could be cleaner" complaints — every finding must cite a rule section.
