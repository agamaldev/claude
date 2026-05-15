---
description: Diagnose and fix a specific bug or failing test. Follows systematic debugging — root cause first, fix second.
argument-hint: <issue description or stack trace or test name>
allowed-tools: Read, Edit, Write, Glob, Grep, Bash(dotnet build:*), Bash(dotnet test:*)
---

# /fix-issue

Fix a defect by going through the cause, not over it.

## Inputs

`$ARGUMENTS` — a description, an error message, a stack trace, or a failing test name.

## Steps

1. **Reproduce or pinpoint.**
   - If it's a failing test, run only that test: `dotnet test --filter FullyQualifiedName~<test-name>`.
   - If it's a runtime error with a stack trace, locate the throwing method and read it.
   - If it's a description ("X is broken when Y"), find the slice that owns the behavior — start with `Grep` on the symptom.
2. **Form a hypothesis** about the root cause. Write it down — one sentence.
3. **Verify the hypothesis** before changing anything. Read the suspect file. Check the call site. If the hypothesis doesn't hold, form a new one.
4. **Plan the smallest fix.** A bug fix touches the slice that owns the behavior; it does **not** refactor surrounding code.
5. **Apply the fix.** Follow [coding-standards.md](../rules/coding-standards.md). Don't add comments explaining the bug — the commit message does that.
6. **Add a failing-first test** if it's a regression of business behavior. Place it next to the existing tests for the same handler/aggregate.
7. **Validate**:
   - `dotnet build HealixaCare.slnx`
   - `dotnet test --filter <relevant>`
   - If frontend, `npx ng build` + the relevant `npm test` filter.
8. **Report** in three lines: root cause, fix, files changed.

## Don't

- Don't "fix" symptoms while the cause is elsewhere — e.g., catching an exception to silence it.
- Don't refactor unrelated code in the same change.
- Don't change a migration that's already been applied. Add a new migration.
- Don't add a try/catch to make a test pass.
- Don't claim done without showing the green test.
