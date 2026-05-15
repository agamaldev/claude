---
description: Audit a module for boundary violations, missing tests, security gaps, and convention drift. Produces a punch list.
argument-hint: <ModuleName>
allowed-tools: Read, Glob, Grep, Bash(git log:*)
---

# /audit-module

Read-only health check for a single module.

## Inputs

`$ARGUMENTS` — module name (e.g., `Patients`).

## Steps

1. **Boundary check** — grep the module folder for `using HealixaCare.Modules.<Other>` (anything that isn't this module). Each hit is a boundary violation.
2. **Slice convention check** — for each `Features/*/*.cs`:
   - Endpoint is `internal sealed : ISlice`.
   - Command/Query is `public sealed record` implementing the right interface.
   - Validator and Handler are `internal sealed`.
   - Endpoint declares `RequireAuthorization()` or has a comment explaining `AllowAnonymous`.
   - Endpoint declares `Produces<>()` for success + at least one failure.
3. **Repo check** — every entity in `Shared/Entities/` has a matching `I<Entity>Repository` + `<Entity>Repository` if it's accessed from features.
4. **Test coverage check** — for each handler in this module, look for a test class under `tests/HealixaCare.Tests/`. List handlers with no test.
5. **Migration check** — every entity has either an `IEntityTypeConfiguration<>` or explicit `OnModelCreating` config. Check the migrations folder for any cross-schema mutation.
6. **Security check**:
   - Anonymous endpoints — list each one and its justification (or lack thereof).
   - PII in logs — grep handlers for `_logger.Log(... command. ...)`.
   - Raw SQL — grep for `FromSqlRaw` or string-interpolated SQL.
7. **Report**:

```
# Module Audit — <ModuleName>

## Boundary violations
- ...

## Convention drift
- ...

## Missing tests
- <Handler> — no test class found

## Migration concerns
- ...

## Security findings
- ...

## Summary
<n> critical, <n> important, <n> suggested
```

## Don't

- Don't fix anything — this is audit-only.
- Don't grade on style — only on rule conformance.
- Don't audit other modules in passing — stay scoped.
