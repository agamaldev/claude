---
description: Analyze and optimize a slow EF Core query or stored procedure. Measures first, changes second.
argument-hint: <file-path or handler-name>
allowed-tools: Read, Edit, Glob, Grep, Bash(dotnet build:*)
---

# /optimize-query

Improve query performance against [.claude/rules/sql-optimization.md](../rules/sql-optimization.md).

## Inputs

`$ARGUMENTS` — a handler name (e.g., `GetAllPatientsHandler`), a file path, or a method name on a repository.

## Steps

1. **Locate the query** — open the handler or repository method.
2. **Capture the generated SQL**:
   - If the project has SQL logging enabled in `appsettings.Development.json`, ask the user to run the endpoint and paste the SQL.
   - Otherwise, inspect the LINQ and predict the SQL shape; note that the prediction is a hypothesis until measured.
3. **Identify the cost driver**, in priority order:
   - Missing `AsNoTracking()` on a read.
   - `Include` chains > 2 levels causing a cartesian explosion → switch to projection or `AsSplitQuery()`.
   - Materialization too early (`.ToList()` then `.Select(...)`) → push projection inside the query.
   - Filter on an unindexed column → propose a new index in `IEntityTypeConfiguration<T>`.
   - Pagination missing or ordered by an unindexed column → add the index, fix the sort column.
   - Function on a column in the WHERE (`WHERE LOWER(x) = ...`) → store normalized at write, query directly.
4. **Propose the change.** State (a) what changes in code, (b) what changes in indexes, (c) expected effect on the plan.
5. **Apply the change** if the user agrees. Keep code changes and index/migration changes in separate commits — code first, migration second.
6. **Verify**: `dotnet build`, then if you can run it, capture the new SQL and compare.

## Don't

- Don't propose `OPTION (LOOP JOIN)` or query hints before fixing indexes.
- Don't add `Include(...)` when the goal is projection.
- Don't refactor the handler unrelated to the query.
- Don't edit an applied migration. New migration.
- Don't drop a global query filter without an explicit reason + test.

## Reference

Sections 1–4 of [sql-optimization.md](../rules/sql-optimization.md) cover read patterns, write patterns, and indexes.
