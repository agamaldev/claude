---
name: sql-optimization
description: Use when diagnosing slow EF Core queries, designing indexes, optimizing pagination or search, or reviewing migrations. Trigger on phrases like "this query is slow", "add an index", "why is X taking N seconds", "optimize this list".
---

# SQL Optimization

## Authority

[.claude/rules/sql-optimization.md](../../rules/sql-optimization.md) — sections 1–9. Read before changing.

## Diagnose-first protocol

1. **Capture the SQL.** Either:
   - Enable EF logging in `appsettings.Development.json` (`"Microsoft.EntityFrameworkCore.Database.Command": "Information"`).
   - Or paste the LINQ + ask the user to run it once.
2. **Run it in SSMS** with "Include Actual Execution Plan" enabled.
3. **Read the plan from right to left**, top to bottom — the wide arrows are the cost drivers.
4. **Form a hypothesis** about the cost driver before changing anything.

## Common patterns and fixes

### Pattern: Slow list endpoint with `Include`

**Symptom:** `GET /api/X` takes seconds even for one page.

**Likely cause:** `Include` chain triggers cartesian explosion.

**Fix:** Project to DTO inside the query.

```csharp
// Before
return await db.Patients
    .Include(p => p.Encounters)
    .Include(p => p.Contacts)
    .Where(p => !p.IsDeleted)
    .Skip(skip).Take(take)
    .ToListAsync(ct);

// After
return await db.Patients
    .AsNoTracking()
    .Where(p => !p.IsDeleted)
    .OrderBy(p => p.Id)
    .Skip(skip).Take(take)
    .Select(p => new PatientResponse(
        p.Id, p.MRN, p.FirstName, p.LastName, /* whatever the response needs */))
    .ToListAsync(ct);
```

### Pattern: Pagination with sort on unindexed column

**Symptom:** First page is fast; deeper pages get slow.

**Likely cause:** sort column has no index — SQL Server scans + sorts every time.

**Fix:** Add a composite index matching the WHERE + ORDER BY:

```csharp
builder.HasIndex(p => new { p.TenantId, p.IsDeleted, p.LastName })
    .HasFilter("[IsDeleted] = 0"); // partial index — Patients still in use
```

### Pattern: Function on a column in WHERE

**Symptom:** `WHERE LOWER(Email) = @p` is slow even though Email has an index.

**Likely cause:** function disables index seek.

**Fix:** Store normalized at write (lowercase Email column) and query it directly. Index on the normalized column.

### Pattern: `EXISTS` instead of `COUNT(*) > 0`

**Symptom:** "Does this record exist" lookups are slow.

**Fix:** EF translates `AnyAsync(...)` to `EXISTS`. Use it:

```csharp
await db.Patients.AnyAsync(p => p.MRN == mrn, ct);  // OK
```

### Pattern: N+1 from a projection that traverses navigation

**Symptom:** Single-page list query issues N+1 SELECT statements.

**Likely cause:** projection accesses a navigation property and forces lazy load (we don't have lazy loading, so this often raises an exception — but in some configurations EF eagerly fetches per-row).

**Fix:** Eager-include via projection. Don't traverse outside the `Select`:

```csharp
.Select(p => new PatientResponse(
    p.Id, p.MRN, p.FirstName,
    p.PrimaryContact == null ? null : p.PrimaryContact.Phone))   // join happens once
```

### Pattern: Split queries for true many-to-many fan-out

**Symptom:** `Include` of two collections produces millions of rows.

**Fix:** `.AsSplitQuery()` — EF issues separate queries and stitches them client-side.

```csharp
db.Patients
  .AsSplitQuery()
  .Include(p => p.Contacts)
  .Include(p => p.Insurances)
```

### Pattern: Missing covering index causes Key Lookups

**Symptom:** plan shows "Key Lookup" inside a Nested Loops Join.

**Fix:** add the needed columns to the index `Include(...)`:

```csharp
builder.HasIndex(p => new { p.TenantId, p.MRN })
    .IncludeProperties(p => new { p.FirstName, p.LastName, p.IsDeleted });
```

## Index design rules

1. Lead with the column that **filters most rows**.
2. Then the column you **filter on**, then the column you **order by**.
3. `IsDeleted` and `TenantId` belong at the **leading position** of most indexes because they're applied to every read via global query filter.
4. Add `IncludeProperties(...)` for the columns the projection selects — turn key lookups into single-index reads.
5. **Don't** add an index for every query — they cost on writes. Index on patterns ≥ 3 queries share.

## Migration discipline

- One migration per change.
- Migration name: `Add<Module><Index>` or `Add<Module><Column>` or `Rename<Module><Thing>`.
- Run **before** committing: `dotnet ef migrations script --idempotent` and read the SQL. If you wouldn't be comfortable running it in prod, fix it.
- **Never** edit an applied migration.

## Forbidden

- Raw SQL string concatenation.
- Disabling change tracking on a write path.
- Disabling a global query filter (`IgnoreQueryFilters`) without a comment + test.
- Adding `OPTION (LOOP JOIN)` or other hints before fixing indexes.
- "Generic" pagination helper that doesn't enforce an ordered key.

## Performance budgets (start here, tune later)

- List endpoint: **p95 < 300ms** for typical page size (20).
- Single-record read: **p95 < 100ms**.
- Write endpoint: **p95 < 500ms** end-to-end.
- Search across millions of rows: backed by a real index. If not feasible with B-tree, use SQL Server full-text index.

Always measure before claiming "fast enough".
