# Rule — Modular Monolith Boundaries

> Modules are units of isolation, not units of deployment (yet). Treat every cross-module reference as a future microservice boundary you'll regret if you cross today.

## 1. The boundary

A module is **everything** under `src/Modules/<Name>/`:
- `HealixaCare.Modules.<Name>` — the business code (Features, Shared, Extensions).
- `HealixaCare.Modules.<Name>.Api` — *optional* per-module API host (currently unused; the live host is `Auth.Api`).

A module **owns** exclusively:
- Its features and slices.
- Its entities, value objects, domain exceptions.
- Its `DbContext`, configurations, migrations.
- Its repositories and services.
- Its module-local error catalog (`<Module>Errors`).

A module **never** owns:
- Another module's entities, repositories, DTOs, or migrations.
- Cross-cutting concerns (JWT, caching, identity) — those live in `Shared.Infrastructure`.

## 2. Allowed dependencies

```
Modules.<Name>           →  Shared.Abstractions, Shared.Domain, Shared.Infrastructure
Modules.<Name>.Api       →  Modules.<Name>, Shared.*, (composition-root host: every module)
Modules.<A>              ↛  Modules.<B>           (NEVER — no project reference)
```

If a feature seems to need to call another module, you have three options, in order of preference:

1. **Don't.** Read the requirement again. Often the dependency points to a missing concept that belongs in `Shared.Abstractions` (e.g., `ICurrentUserService`).
2. **Integration event.** Publish from module A, handle in module B. Event lives in `Shared.Abstractions/IntegrationEvents`. Handlers are inside the consuming module.
3. **Read-only contract.** Expose an interface in `Shared.Abstractions` (e.g., `IPatientLookup`) and implement it in the owning module. The interface returns DTOs, never entities.

## 3. Database

- One physical SQL Server database today (`HealixaCareDb`), shared across modules.
- One `DbContext` per module, registered in each module's `Add<Module>Module` extension.
- Tables for module X should live in schema `[<Module>]` (e.g., `[Patients].[Patient]`, `[Auth].[User]`). The migration projects target their own schema.
- A module **never** queries another module's tables directly — not via raw SQL, not via a `DbContext.Set<>`. Cross-module reads go through the read-only contract.

## 4. Composition root

There is exactly **one** composition root today: `HealixaCare.Modules.Auth.Api`. Its `Program.cs`:

1. Builds the host.
2. Adds shared infrastructure (versioning, behaviors, caching, JWT, health checks).
3. Calls every `Add<Module>Module(builder.Configuration)`.
4. Maps slices and runs.

This is acceptable while the system is one deployable. **It must not grow business logic.** No endpoints in `Program.cs`. No DI registrations that aren't either shared-infra or a module's `Add<Module>Module`.

## 5. Future microservice extraction

When a module is ready to leave:

1. Its `HealixaCare.Modules.<Name>.Api` becomes its own composition root, with only its own module + `Shared.*`.
2. Its `DbContext` connection string points to its own database server (no more shared physical DB).
3. Integration events get a broker (RabbitMQ, Azure Service Bus) — the contract in `Shared.Abstractions` already exists; only the transport changes.
4. Read-only contracts get an HTTP adapter (gRPC or REST).

Today's design supports this lift. **Do not add anything today that would block it** (no shared mutable static state, no direct cross-module DbSet access, no shared transactional scope across modules).

## 6. Anti-patterns to reject

| Smell | What it actually means | Fix |
|---|---|---|
| `using HealixaCare.Modules.Billing.X` inside `Patients` | Coupling | Use integration event or `Shared.Abstractions` port |
| A repository in `Patients` queries an `Auth` table | Boundary violation | Read-only port owned by Auth, consumed by Patients |
| A migration in `Patients` modifies an `Auth` table | Catastrophic | Migration must stay inside its module's schema |
| `DbContext` registered with the same name in two modules | DI conflict | Each module uses a uniquely-named context class |
| Shared `static` cache across modules | Hidden coupling | Use `ICacheService` keyed per module |

## 7. Boundary review checklist

Before merging any cross-cutting change:

- [ ] No new `ProjectReference` between `Modules.<A>` and `Modules.<B>`.
- [ ] No new `using HealixaCare.Modules.<B>.*` from inside `Modules.<A>` (other than via `Shared.Abstractions`).
- [ ] No new table or migration that touches a schema not owned by this module.
- [ ] Any cross-module data access goes through `Shared.Abstractions` ports.
- [ ] Integration events are records under `Shared.Abstractions/IntegrationEvents`, named in past tense (`PatientRegistered`, `InvoicePaid`).
