# CLAUDE.md — HealixaCare ERP

> Single source of truth for AI-assisted development. Read this BEFORE doing anything.
> The detailed rules are in [.claude/rules/](.claude/rules/). The skills are in [.claude/skills/](.claude/skills/).
> Specialized workflows are in [.claude/commands/](.claude/commands/) and [.claude/agents/](.claude/agents/).

---

## 1. What this is

**HealixaCare** is an enterprise ERP for healthcare, built as a **modular monolith** with **vertical-slice CQRS** on .NET 10 and an Angular 21 SPA.

- **Backend:** ASP.NET Core 10 (C# 13), EF Core 10, SQL Server, MediatR 12, FluentValidation 12, HybridCache (in-memory + Redis), JWT.
- **Frontend:** Angular 21 standalone components, Angular Material, @ngx-translate, feature-based folders.
- **Persistence:** SQL Server. Each module owns its own `DbContext`; the physical database is currently shared, logically separated per module.
- **Tests:** xUnit + FluentAssertions + NSubstitute.

The system targets a single deployable host today (`HealixaCare.Modules.Auth.Api` is the composition root), with module isolation strong enough to extract into separate services later without rewriting features.

---

## 2. Solution layout

```
src/
├── Shared/
│   ├── HealixaCare.Shared.Abstractions/   # CQRS, Result<T>, Slices, Behaviors, Persistence ports, Identity ports, Caching ports
│   ├── HealixaCare.Shared.Domain/         # Entity<TKey>, AggregateRoot<TKey>, DomainException
│   └── HealixaCare.Shared.Infrastructure/ # JWT, HybridCache, GenericRepository, AddJwtAuthentication, AddMediatRBehaviors
│
├── Modules/
│   ├── Auth/                              # Authentication + Users + Settings + Notifications + Templates + CustomFields
│   │   ├── HealixaCare.Modules.Auth/      # Features + Shared (Entities, Data, Repositories, Errors, Services)
│   │   └── HealixaCare.Modules.Auth.Api/  # Composition root — Program.cs hosts ALL modules today
│   ├── Patients/                          # Patients, Appointments, Encounters, Prescriptions, LabResults, Bookings, …
│   ├── Billing/
│   ├── HR/
│   ├── Inventory/
│   ├── Accounting/
│   └── Catalog/                           # Sample CRUD module (kept as a working reference)
│
└── Frontend/
    └── healixacare-web/                   # Angular 21
        └── src/app/
            ├── core/        # guards, interceptors, services, models, constants
            ├── shared/      # components, directives, layouts
            └── features/    # accounting, auth, billing, dashboard, home, hr, inventory, patients, reports, settings

tests/
└── HealixaCare.Tests/
```

The **slnx** is the canonical solution definition (`HealixaCare.slnx`), not a `.sln`.

---

## 3. Core conventions (do not violate)

### Backend

1. **Vertical slice per feature** — one C# file per use case containing: Endpoint (`ISlice`) + Command/Query record + Validator + Handler + Response DTO.
   Example: [`src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/CreatePatient.cs`](src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/CreatePatient.cs).
2. **No exceptions for flow control** — handlers return `Result<T>` / `Result`. Domain invariants may throw `DomainException`.
3. **MediatR pipeline order**: `LoggingBehavior` → `ValidationBehavior` → `TransactionBehavior` → `ExceptionHandlingBehavior` → `CachingBehavior`.
4. **Marker interfaces drive behavior**: `ITransactional` (commands), `ICacheable` (queries).
5. **Endpoints are `internal sealed`** classes implementing `ISlice`. They are auto-discovered via `RegisterSlices` and mapped with `MapSlices`.
6. **Commands & Queries are `public sealed record`**. Validators & Handlers are `internal sealed`.
7. **Module isolation** — modules MUST NOT reference each other's projects. Cross-module communication goes through `IntegrationEvents` in `Shared.Abstractions`.
8. **Each module owns its `DbContext`**. Migrations live under that module.
9. **Repositories are feature-scoped, not generic** — prefer `IPatientRepository` over `IRepository<Patient>`. Use `GenericRepository<>` only as a base class if it genuinely simplifies a repo, never directly from a handler.
10. **Identifiers**: route by integer surrogate `Id`, expose `Uuid` (Guid) externally where needed for opaque references.

### Frontend

1. **Standalone components only.** No NgModules.
2. **Feature folders** under `src/app/features/<feature>/{components,services,models,<feature>.routes.ts}`.
3. **Lazy routes** — every feature exposes a `routes.ts` and is loaded with `loadChildren: () => import(...)`.
4. **Signals + new control flow** (`@if`, `@for`, `@switch`). Avoid `*ngIf` / `*ngFor` in new code.
5. **DI via `inject()`**, not constructor injection in new code.
6. **Reactive Forms** for anything beyond trivial inputs.
7. **i18n keys via `@ngx-translate`** — never hard-code user-facing strings.
8. **Shared UI** lives in `src/app/shared/components`. Anything used by 2+ features goes there.

### SQL / EF Core

1. **No `Include` chains > 2 levels** without a justification comment. Project to DTO instead.
2. **Reads should be `AsNoTracking`**. Writes go through the aggregate.
3. **Pagination is mandatory** for list endpoints (`PagedResult<T>`).
4. **Indexes** are explicit in `IEntityTypeConfiguration<T>` — not implicit.
5. **Soft delete** via `Entity<TKey>.IsDeleted`. Global query filter is required.
6. **Migrations** are per-module and added with the module project as `--project` and its `.Api` as `--startup-project`.

---

## 4. Known inconsistencies (in this repo today)

These are real and intentional to document rather than silently fix. See [ARCHITECTURE_RECOMMENDATIONS.md](ARCHITECTURE_RECOMMENDATIONS.md) for the path forward.

- Entities expose both inherited `Id` (from `Entity<int>`) **and** a domain-named key like `Patient_ID`, `User_ID`. New code should pick one and stop adding the duplicate.
- Multiple `*.Api` projects exist, but **only `HealixaCare.Modules.Auth.Api` is the live host** that composes every module.
- All module `DbContext`s currently point at the same physical database (`HealixaCareDb`). The shape is multi-context-single-db. Schema-per-module is the next step, not a separate database per module.
- `HR`, `Billing`, `Inventory`, `Accounting` modules exist in `src/Modules/` but are **not yet listed in `HealixaCare.slnx`** — they compile via `Program.cs` references. Add them to the slnx when they become first-class.
- `appsettings.json` ships a default JWT secret and `AllowAll` CORS — both must change before any non-dev environment.

---

## 5. How to run

```powershell
# Build the whole solution
dotnet build HealixaCare.slnx

# Run the API host (composes all modules)
dotnet run --project src/Modules/Auth/HealixaCare.Modules.Auth.Api

# Migrations (example — Patients module)
dotnet ef migrations add <Name> `
  --project src/Modules/Patients/HealixaCare.Modules.Patients `
  --startup-project src/Modules/Auth/HealixaCare.Modules.Auth.Api

dotnet ef database update `
  --project src/Modules/Patients/HealixaCare.Modules.Patients `
  --startup-project src/Modules/Auth/HealixaCare.Modules.Auth.Api

# Tests
dotnet test tests/HealixaCare.Tests/HealixaCare.Tests.csproj

# Angular
cd src/Frontend/healixacare-web
npm install
npm start
```

Swagger: `https://localhost:5001/swagger` after `dotnet run`.

---

## 6. AI workflow rules

When working on this codebase, in order of priority:

1. **Read the relevant rule** in [.claude/rules/](.claude/rules/) before touching code. The rule overrides general best-practice instincts.
2. **Use the matching skill** in [.claude/skills/](.claude/skills/) when the task is structural (new feature, new module, query optimization, UI generation).
3. **Use a slash command** in [.claude/commands/](.claude/commands/) for repeatable operations (`/create-feature`, `/generate-module`, `/review`, etc.).
4. **Dispatch an agent** in [.claude/agents/](.claude/agents/) for cross-cutting reviews (`backend-architect`, `security-auditor`, etc.).
5. **Never** refactor unrelated code in the same change. One slice, one concern.
6. **Never** introduce a generic repository, a new abstraction layer, or a new pattern without justifying it against [rules/coding-standards.md](.claude/rules/coding-standards.md).

### Forbidden by default

- Editing migrations after they are committed.
- Cross-module direct project references.
- Adding `dynamic`, broad `catch (Exception)`, or `throw` for flow control.
- Adding `*` CORS or wildcard JWT audiences for non-dev environments.
- Renaming public DTOs/contracts without a deprecation step.
- Using `Result<T>` AND throwing for the same logical failure.
- Bypassing pipeline behaviors with direct service calls in endpoints.

### Required by default

- Run `dotnet build HealixaCare.slnx` after backend changes.
- Run `dotnet test` if anything in `Shared/` or behavior pipelines changed.
- Run `ng build` after Angular changes that touch routing, DI, or shared components.
- Wire new endpoints into the existing `MapSlices` pipeline — never add a controller.
- Every new endpoint declares `Produces<>()` for success and at least one failure status.

---

## 7. Quick file finder

| Need | Look at |
|---|---|
| Reference vertical slice | [`Features/Patients/CreatePatient.cs`](src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/CreatePatient.cs), [`Features/Patients/GetAllPatients.cs`](src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/GetAllPatients.cs) |
| MediatR pipeline | [`Shared.Abstractions/Behaviors/`](src/Shared/HealixaCare.Shared.Abstractions/Behaviors/) |
| Result type | [`Shared.Abstractions/Common/Result.cs`](src/Shared/HealixaCare.Shared.Abstractions/Common/Result.cs) |
| Entity base | [`Shared.Domain/Entity.cs`](src/Shared/HealixaCare.Shared.Domain/Entity.cs) |
| Module DI bootstrap | [`Modules/Auth/.../Extensions/AuthModuleExtensions.cs`](src/Modules/Auth/HealixaCare.Modules.Auth/Extensions/AuthModuleExtensions.cs) |
| Composition root | [`Modules/Auth/HealixaCare.Modules.Auth.Api/Program.cs`](src/Modules/Auth/HealixaCare.Modules.Auth.Api/Program.cs) |
| JWT / Caching / Versioning DI | [`Shared.Infrastructure/DependencyInjection.cs`](src/Shared/HealixaCare.Shared.Infrastructure/DependencyInjection.cs) |
| Frontend app shell | [`src/Frontend/healixacare-web/src/app/app.ts`](src/Frontend/healixacare-web/src/app/app.ts) |

---

## 8. When in doubt

Default to the simplest thing that respects the rules above. Three similar slices is fine. A premature abstraction is not.
