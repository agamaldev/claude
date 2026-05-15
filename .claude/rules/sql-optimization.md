# Rule — SQL & EF Core Optimization

> Performance problems in ERP land are almost always in the read path. This rule biases every choice toward "explain the plan first, optimize the indexed thing, project to the smallest DTO".

## 1. Reads

- **`AsNoTracking()` on every read.** Repositories used by queries return untracked entities by default.
- **Project to DTO inside the query** when possible — `.Select(p => new PatientResponse(...))` runs at SQL, not in memory.
- **No `.ToList()` then `.Select()`** — that materializes the entity graph first.
- **Pagination is mandatory** for any list endpoint. Use `PagedResult<T>` with `Skip`/`Take` + a separate count query (or `CountAsync()`).
- **No `Include` chains > 2 levels** without a `// Why:` comment.
- **Split queries** (`AsSplitQuery()`) when a `LEFT JOIN` fan-out is causing cartesian explosions.

## 2. Writes

- Through the **aggregate factory** (`Patient.Create(...)`) — never via `new Patient { ... }` outside the entity.
- Through the **`IUnitOfWork`** to commit. Don't call `_db.SaveChangesAsync()` in two places per slice.
- **One aggregate per transaction.** If a slice touches two aggregates, that's a flag — extract one into an integration-event handler.

## 3. Indexes

Indexes are **explicit** in `IEntityTypeConfiguration<T>`:

```csharp
builder.HasIndex(p => p.MRN).IsUnique();
builder.HasIndex(p => new { p.TenantId, p.IsDeleted, p.LastName });
```

Rules:
- **Every foreign key** has an index (EF doesn't always auto-create one for non-cluster scenarios).
- **Every common filter column** has an index, ideally a composite that matches the WHERE shape.
- **`IsDeleted` + `TenantId` should be the leading columns** of most filter indexes (these are global-filter columns).
- **Covering indexes** (`Include(...)`) for hot list queries to avoid key lookups.

## 4. Query patterns

- **Search**: `EF.Functions.Like(...)` over `Contains` when the column is indexed. Otherwise full-text indexes for free-form search.
- **Sorting**: must be on an indexed column when paginating, otherwise plan estimates degrade fast.
- **OR clauses**: split into `UNION` if the planner picks a bad index — measure first.
- **`COUNT(*)`** is fine. **`COUNT(column)`** has nullability semantics — know what you're asking for.

## 5. Global query filters

- Apply on the `DbContext` once, not per query:

```csharp
modelBuilder.Entity<Patient>().HasQueryFilter(p => !p.IsDeleted && p.TenantId == _currentTenant.TenantId);
```

- **Never** disable a query filter (`IgnoreQueryFilters()`) without a comment and a test.

## 6. Schema discipline

- One schema per module (`[Patients].[Patient]`, `[Auth].[User]`).
- Naming: PascalCase tables, PascalCase columns. Singular table names (`Patient` not `Patients`).
- Audit columns (`CreatedOn`, `CreatedBy`, `ModifiedOn`, `ModifiedBy`, `IsDeleted`, `DeletedBy`, `DeletedOn`, `TenantId`, `Uuid`) are inherited from `Entity<TKey>` and configured once in a base configuration helper.
- Money: `decimal(18, 4)`. Strings with known max: explicit `HasMaxLength`. Don't default to `nvarchar(MAX)`.
- Dates that represent "a calendar day" use `date`, not `datetime2`.

## 7. Migrations

- One migration = one logical change. Don't bundle "add column + rename + add table".
- **Never edit a migration after it's committed.** Add a new one.
- Migration name: `<Verb><What>` — `AddPatientEmailIndex`, `RenameLabResultStatus`.
- For data backfills, use `migrationBuilder.Sql("...")` inside the migration's `Up`, and write the reverse in `Down`.
- Long-running migrations (large backfills) → split into a schema migration + a separate runtime backfill job.

## 8. Profiling

- Suspect slow query? Capture the SQL via `LogTo(Console.WriteLine, LogLevel.Information)` in `appsettings.Development.json`, drop it into SSMS, look at the actual execution plan.
- **Key lookups** in the plan = your index is not covering. Add `Include(...)` columns.
- **Index scans on big tables** = your index doesn't match the WHERE. Add a composite index in the right column order.
- **Hash joins on small lookup tables** = consider `OPTION (LOOP JOIN)` only after you've ruled out missing stats / outdated statistics.

## 9. Forbidden by default

- Raw SQL string interpolation (`$"SELECT ... {userInput}"`) — use parameterized `FromSqlInterpolated` instead.
- `.Where(...).First()` without an `OrDefault` and a null check.
- N+1 from a property access inside a `.Select(...)` over an untracked query that lazy-loads. We don't have lazy loading; if you trip it, redesign the projection.
- `Include` in a write path. Load only what the aggregate needs.
- Disabling change tracking on write paths.

## 10. Review checklist

- [ ] Reads are `AsNoTracking()` and project to DTO.
- [ ] Writes go through aggregate + UoW.
- [ ] List endpoint paginates and orders by an indexed column.
- [ ] New WHERE column has a matching index or a comment explaining why not.
- [ ] No `Include` chains > 2 without justification.
- [ ] Migration name is descriptive; `Down` is implemented.
- [ ] No raw SQL with string concatenation.
