# Architecture Recommendations — HealixaCare

> Audit of the current state and a **non-breaking** refactor path. Each item lists priority, scope, why, and the migration step. Nothing here requires rewriting the application.

---

## A. Findings (what the audit surfaced)

### A1. Duplicate primary-key property on aggregates  *(Low impact, high noise)*

Entities like [`Patient`](src/Modules/Patients/HealixaCare.Modules.Patients/Shared/Entities/Patient.cs) inherit `Id` from `Entity<int>` but also expose a domain-named key (`Patient_ID`, `User_ID`). Both get persisted; downstream code uses both inconsistently — handlers return `patient.Patient_ID`, some queries use `Id`.

### A2. Multiple `*.Api` projects, one real composition root

`HealixaCare.Modules.<X>.Api` projects exist for Auth, Catalog, etc. — but only [`Auth.Api/Program.cs`](src/Modules/Auth/HealixaCare.Modules.Auth.Api/Program.cs) actually composes all modules and is the deployable host. The other `.Api` projects build but are not the deployed entry points.

### A3. Modules not listed in the slnx

[`HealixaCare.slnx`](HealixaCare.slnx) lists Auth, Catalog, Patients, Shared. Yet `Billing`, `HR`, `Inventory`, `Accounting` exist in `src/Modules/` and are loaded by `Auth.Api`'s `Program.cs`. They build via the project graph but are invisible to the solution.

### A4. Insecure defaults in committed `appsettings.json`

[`appsettings.json`](src/Modules/Auth/HealixaCare.Modules.Auth.Api/appsettings.json) ships a hardcoded JWT secret. `Program.cs` registers `AllowAll` CORS. `RequireHttpsMetadata = false`. Acceptable for dev only — but the file is committed and the values look production-shaped.

### A5. Shared physical database

All module `DbContext`s point at `HealixaCareDb`. This is a multi-context-single-db setup. It works, but the schema doesn't yet enforce per-module ownership (no `[Patients].[Patient]` style schemas evident in the migrations folder structure).

### A6. Repository sprawl per module

[`Patients/Shared/Repositories/`](src/Modules/Patients/HealixaCare.Modules.Patients/Shared/Repositories/) has 20+ repositories. Many are thin pass-throughs to `DbContext`. Some are likely unused by current features.

### A7. Big aggregates without invariants

`Patient` has ~20 nullable fields and a `Create(...)` factory with the entire constructor list. Few invariants are enforced; most fields are "trust the caller". This is OK but begs for a `PatientProfile` value object or per-section update commands when the entity grows further.

### A8. Generic repository present but mostly unused

[`Shared.Infrastructure/Persistence/GenericRepository.cs`](src/Shared/HealixaCare.Shared.Infrastructure/Persistence/GenericRepository.cs) exists. Module repositories don't inherit from it. Whether to keep it depends on whether new repositories actually want a base; if not, delete it.

### A9. No analyzer / .editorconfig

Nothing enforces the rules at build time. `dotnet format` works but isn't gated. Code review catches violations after the fact.

### A10. Frontend lockfile not committed

`package.json` is committed, but `package-lock.json` isn't visible in the slnx-tracked structure. Builds are non-reproducible across environments.

### A11. The Auth module is also a "kitchen-sink" module

Auth currently hosts `Authentication, CustomFields, Dashboard, Notifications, Settings, Templates, Users`. Some of these (Notifications, Settings) likely belong in their own module or in a `Platform` module.

---

## B. Recommendations — prioritized

| ID | Priority | Effort | Impact | Title |
|---|---|---|---|---|
| R1 | P0 | S | High | Replace default JWT secret and CORS with environment-driven config |
| R2 | P0 | S | High | Add `.editorconfig` + enable nullable + analyzer ruleset |
| R3 | P1 | S | Medium | Commit `package-lock.json` and pin Node version in `package.json#engines` |
| R4 | P1 | M | High | Add `Billing`, `HR`, `Inventory`, `Accounting` projects to `HealixaCare.slnx` |
| R5 | P1 | M | Medium | Adopt per-module SQL schemas (`[Patients]`, `[Auth]`, …) on new tables; backfill incrementally |
| R6 | P1 | S | Low | Stop adding duplicate `<Entity>_ID` properties; canonicalize on inherited `Id` |
| R7 | P2 | M | Medium | Extract `Notifications` and `Settings` out of `Auth` into their own modules |
| R8 | P2 | M | Medium | Remove unused repositories; merge thin pass-throughs into the few that handlers actually call |
| R9 | P2 | M | High | Introduce `IntegrationEvents` for cross-module reactions (already designed, not yet used) |
| R10 | P2 | M | High | Wire CI: `dotnet build` + `dotnet test` + `npm ci && npm run build` + `dotnet format --verify-no-changes` |
| R11 | P3 | L | High | Adopt OpenTelemetry tracing across the pipeline (replace ad-hoc logging) |
| R12 | P3 | L | Medium | Split read models from write models for read-heavy aggregates (Patients dashboard) |

---

## C. Migration plans (non-breaking, incremental)

### R1 — Secrets and CORS hygiene  *(P0, 1 day)*

1. Move `JwtSettings.Secret` out of `appsettings.json`. Use `dotnet user-secrets` in dev and environment variables in non-dev.
2. Replace `AllowAll` CORS with a configured allow-list:
   ```csharp
   builder.Services.AddCors(options =>
       options.AddPolicy("App", p => p.WithOrigins(builder.Configuration["Cors:Origins"].Split(','))
                                       .AllowAnyHeader().AllowAnyMethod()));
   ```
3. Add a startup guard: if `JwtSettings.Secret` length < 32 or equals the dev default in `Production`, fail fast.

**Compatibility:** Dev keeps working with user-secrets; prod gains a guard.

### R2 — `.editorconfig` + analyzers  *(P0, 1 day)*

Add a repo-root `.editorconfig` that codifies the rules in [.claude/rules/coding-standards.md](.claude/rules/coding-standards.md):

```ini
root = true

[*.cs]
indent_style = space
indent_size = 4
end_of_line = crlf
charset = utf-8-bom
insert_final_newline = true
trim_trailing_whitespace = true

dotnet_diagnostic.CA1062.severity = warning   # validate args
dotnet_diagnostic.CA2007.severity = none       # ConfigureAwait noise
dotnet_diagnostic.IDE0058.severity = none      # discard returns
dotnet_diagnostic.IDE0060.severity = warning   # unused params
csharp_style_namespace_declarations = file_scoped:warning
csharp_prefer_simple_using_statement = true:suggestion
csharp_prefer_static_local_function = true:suggestion
```

Add `<TreatWarningsAsErrors>true</TreatWarningsAsErrors>` in a `Directory.Build.props` at the repo root.

**Compatibility:** Start with a clean warnings baseline; existing warnings get either fixed or downgraded explicitly.

### R3 — Reproducible frontend builds  *(P1, half day)*

```bash
cd src/Frontend/healixacare-web
npm install                           # generates package-lock.json
echo '/package-lock.json' >> .gitignore   # remove this if you already gitignored it
git add package-lock.json
```

Add to `package.json`:

```json
"engines": {
  "node": ">=20.10.0 <23",
  "npm": ">=10"
}
```

### R4 — Solution membership  *(P1, half day)*

Edit `HealixaCare.slnx` to include every module project that participates in the build graph. Today, `Billing`, `HR`, `Inventory`, `Accounting` are loaded by `Auth.Api`'s `Program.cs` but missing from the slnx. Add them under the same `<Folder Name="/src/Modules/<Name>/">` pattern as Auth.

### R5 — Per-module schemas  *(P1, 1–2 days, incremental)*

For each new migration in a module, declare the schema:

```csharp
protected override void OnModelCreating(ModelBuilder modelBuilder)
{
    modelBuilder.HasDefaultSchema("Patients");
    // … entity configurations …
}
```

Existing tables stay on `dbo` until a maintenance window allows a rename migration. Going forward, **new modules use their schema from day one**.

### R6 — Canonical `Id`  *(P1, 1 day)*

1. New entities: do not add `<Entity>_ID`. Use inherited `Id`.
2. New slices: return `entity.Id`, not the duplicate.
3. Old entities: keep both fields for now. When you next touch the entity, deprecate the duplicate with an `[Obsolete("Use Id")]`. Remove after one release.

**Compatibility:** Public DTOs that exposed `Patient_ID` keep the field shape — only the source property name on the entity changes. If you need to rename in DTOs too, add the new field, dual-write, then remove the old field in a later release.

### R7 — Split `Auth` kitchen-sink  *(P2, 3–5 days)*

Move:
- `Features/Notifications/` → new module `Modules.Notifications`.
- `Features/Settings/` → new module `Modules.Platform` (or `Modules.Settings`).
- `Features/Templates/` → likely stays in `Platform`.
- `Features/CustomFields/` → likely stays in `Platform`.

For each move:
1. Create the new module with [/generate-module](.claude/commands/generate-module.md).
2. Move feature files. Update namespace.
3. Move related entities to the new module's `Shared/Entities/`.
4. Move repositories.
5. Update `Program.cs` registration.
6. Add a migration that renames any tables to the new schema (or keeps them on `dbo` if not yet schema-namespaced).

### R8 — Repository hygiene  *(P2, 2–3 days)*

For each module:
1. List all repositories in `Shared/Repositories/`.
2. For each, grep where it's referenced.
3. Delete unreferenced repositories.
4. Merge thin pass-throughs: if `IFooRepository` exposes only `Get`, `Add`, `Update`, `Delete`, replace it with a base `EntityRepository<Foo>` and keep the interface only when handlers actually call domain-specific methods.

### R9 — Real integration events  *(P2, 2 days for the first event)*

The plumbing exists in `Shared.Abstractions/IntegrationEvents/`. Make it real:

1. Define `PatientRegistered` in `Shared.Abstractions/IntegrationEvents/PatientRegistered.cs`.
2. Publish from `CreatePatientHandler` after `SaveChangesAsync`.
3. Handle in `Modules.Billing.Features.Customers.Reactions.CreateCustomerOnPatientRegistered` (creates a billing customer row idempotently).
4. Add a test that proves the handler runs when the event publishes.

This unlocks future Billing/Patients decoupling without coupling them today.

### R10 — CI gates  *(P2, 1 day)*

A minimal GitHub Actions workflow that runs:

```yaml
- run: dotnet restore HealixaCare.slnx
- run: dotnet build HealixaCare.slnx --no-restore --warnaserror
- run: dotnet test tests/HealixaCare.Tests/HealixaCare.Tests.csproj --no-build --filter Category!=Integration
- run: dotnet format --verify-no-changes HealixaCare.slnx
- working-directory: src/Frontend/healixacare-web
  run: npm ci && npm run build
```

Plus a `weekly-integration.yml` that runs `Category=Integration` against an ephemeral SQL Server in a container.

### R11 — OpenTelemetry  *(P3, 1 week)*

Replace `LoggingBehavior`'s manual logging with `Activity`-based tracing:
- Pipeline behavior wraps each handler in an Activity named `Mediator.<RequestType>`.
- HTTP + EF Core auto-instrumentation give end-to-end traces.
- Export to OTLP collector → Tempo/Jaeger.
- Drop ad-hoc `_logger.LogInformation("Handling ...")` lines — span attributes replace them.

### R12 — Read models  *(P3, ongoing)*

For dashboards (`Patients/Features/Dashboard/...`) that aggregate across multiple tables:

1. Define a read DTO (`PatientDashboardView`).
2. Build a denormalized projection — could be a SQL view (`vPatientDashboard`) or a materialized table refreshed by integration events.
3. The query handler reads from the view directly with `AsNoTracking`.

Don't normalize a read model the way you'd normalize a write model.

---

## D. Folder restructuring suggestions

Today's layout works. The only **structural** suggestion is adding a `Platform/` parent under `src/Modules/` for cross-cutting "platform" modules that aren't strictly business domains:

```
src/Modules/
├── Auth/                    # identity, users, roles
├── Platform/                # ← NEW
│   ├── Notifications/
│   ├── Settings/
│   ├── Templates/
│   └── CustomFields/
├── Catalog/
├── Patients/
├── Billing/
├── HR/
├── Inventory/
└── Accounting/
```

This is purely cosmetic — none of the project paths need to move yet. Defer until R7 (the Auth split) lands.

---

## E. Performance recommendations

| Area | Recommendation |
|---|---|
| Lookup tables (cities, blood types, marital statuses) | Mark queries `ICacheable`. They already exist; just opt-in. |
| Patient list | Confirm composite index on `(TenantId, IsDeleted, LastName)`; add `Include` of `FirstName, MRN, Phone` to make it covering. |
| Appointment search | Filtered index on `(DoctorId, ScheduledOn)` with `WHERE Status IN ('Booked','Confirmed')`. |
| Lab results | Likely a hot read path — consider a read-model table (`vLabResultLatestByPatient`). |
| Dashboard counts | One scalar-query handler per metric; cache 60s. Don't compute on every request. |

---

## F. Scaling strategy

**Single-host, vertical scale today.** This is fine for the typical ERP traffic profile.

When traffic outgrows one host:

1. **Move Redis cache to a managed instance** if not already.
2. **Stateless sessions** — JWT already is; just confirm refresh-token storage is in SQL/Redis, not in-memory.
3. **Horizontal scale Auth.Api** — sticky sessions are unnecessary (stateless).
4. **Move long-running work out of the request thread** — outbox table + worker for emails, integration events, exports.
5. **Read replicas** — point read-heavy `DbContext`s to a read replica connection string when introduced.

---

## G. Future microservice extraction

You're already 80% there architecturally. To extract a module:

1. The module's `.Api` host becomes its own deployment.
2. Its connection string points to its own database.
3. Replace the in-process `IPublisher` with a broker for integration events.
4. Replace synchronous read ports (`IPatientLookup`) with HTTP/gRPC clients on the consumer side, HTTP/gRPC endpoints on the producer side.
5. Tracing across services via OpenTelemetry trace IDs (already a foundation if R11 lands).

**Don't extract until you have a real reason** — independent deploy cadence, independent scaling, or a team-boundary forcing function. Architectural cleanliness is not a reason on its own.

---

## H. Implementation priority — the next 4 weeks

| Week | Goal |
|---|---|
| 1 | R1 (secrets/CORS), R2 (.editorconfig + analyzers), R3 (lockfile), R4 (slnx) |
| 2 | R5 (per-module schemas on new tables), R6 (canonical `Id`), R10 (CI gates) |
| 3 | R7 (start Auth split — Notifications first), R8 (repository pruning) |
| 4 | R9 (first real integration event end-to-end), R11 planning |

P3 items (R11, R12) are quarterly horizons, not weekly.

---

## I. What this audit deliberately does NOT recommend

- **Splitting into separate databases per module today.** The single physical DB with per-module `DbContext`s is fine; the boundary lives in the code, not the storage.
- **Rewriting handlers to a layered project quartet (Application/Domain/Infrastructure/Presentation).** Vertical slices are working. Layered would be more code, not less.
- **Adopting AutoMapper.** Manual mapping in handlers is more readable and faster.
- **Generic repository as the default.** Named repositories are the pattern.
- **Switching the SPA to a React/Next.js stack.** Angular 21 is a solid, current choice.

Stay pragmatic. Keep changes incremental. Every step should leave the system in a deployable state.
