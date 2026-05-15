---
name: clean-architecture
description: Use when applying clean-architecture concepts pragmatically — keeping handlers free of infrastructure, defining ports, deciding what belongs in Shared.Abstractions vs Shared.Infrastructure vs a module. Trigger on "where should this go", "should I put this in Shared", "is this a port or adapter", "decoupling X from Y".
---

# Clean Architecture (Pragmatic)

## Stance

We use **clean-architecture concepts** without the four-project-per-module ritual. The seam is between **ports** (`Shared.Abstractions`) and **adapters** (`Shared.Infrastructure` and each module's `Shared/Repositories`, `Shared/Services`, `Shared/Data`).

The slice is the unit of work, not the layer.

## Where does X go?

```
Concept                                  → Project
─────────────────────────────────────────────────────────────────────────────────
Port (interface) the handler depends on  → Shared.Abstractions/<Domain>/
Adapter (implementation) for that port   → Shared.Infrastructure/<Domain>/  (cross-cutting)
                                            OR
                                           Modules.<X>/Shared/Repositories|Services/  (module-specific)
DTO that crosses module boundaries       → Shared.Abstractions/<Domain>/
Entity                                   → Modules.<X>/Shared/Entities/
DbContext + Configurations               → Modules.<X>/Shared/Data/
Error catalog                            → Modules.<X>/Shared/Errors/
Cross-cutting behavior (MediatR pipeline)→ Shared.Abstractions/Behaviors/  (interface)
                                           Shared.Infrastructure has the wiring DI
Integration event                        → Shared.Abstractions/IntegrationEvents/
```

Rule of thumb: **if more than one module needs it, it goes in `Shared.Abstractions`.** Implementation may live elsewhere.

## Ports we already have

- `ICurrentUserService` — who is the caller? Comes from JWT.
- `IUnitOfWork` — commit the transaction (each module's `DbContext` exposes one).
- `IPasswordHasher` — BCrypt today.
- `IJwtTokenService` — generate access + refresh tokens.
- `ICacheService` — `HybridCache` wrapper.
- `ISlice` — endpoint registration marker.
- `ICommand`, `ICommand<T>`, `IQuery<T>`, `IPipelineBehavior<,>`.
- `ITransactional`, `ICacheable` — marker interfaces.

Don't reinvent these. Reuse first.

## When to add a new port

Add a port only if:

1. **A handler genuinely needs a capability that isn't already a port**, **AND**
2. **You can name the capability without naming the implementation**.

Bad: `ISmtpEmailSender`. Names the implementation.
Good: `IEmailSender`. Names the capability.

If you can't pick a name without prefixing the tech, it's not yet a port — it's an adapter looking for a home.

## Dependency rule

```
Slice (Features/X.cs) → Module Shared (Entities, Repositories, Services) → Shared.Abstractions
                                                                          ↑
                                                Shared.Infrastructure ────┘
```

- Handlers depend on `Shared.Abstractions` ports + module-specific ports.
- Module-specific ports' implementations live in the module's `Shared/Repositories` or `Shared/Services`.
- **Nothing depends on `Shared.Infrastructure` except the composition root.** Infrastructure is wired up at startup; nobody else needs to reference it.

This is what keeps the slices testable: a handler mocks the port; the adapter is irrelevant to the test.

## What we deliberately don't do

- **Domain/Application/Infrastructure/Presentation project quartet per module.** Vertical slices replace it. The aggregate-shared code in `Modules/<X>/Shared/` is the equivalent of "domain + application" without the cost of four projects.
- **Mediator inside handlers chaining to other handlers.** Slices are flat. Cross-slice dependencies go through extracted services or integration events.
- **Use cases as separate classes.** The handler IS the use case.
- **Domain events on the entity surface.** Use integration events (cross-module) or in-handler `IPublisher.Publish` (in-module reactions) — but only when needed.

## Anti-corruption layers

When integrating with an external system (LIS, payment gateway, external EHR), the adapter lives in a module's `Shared/Services/<External>Adapter.cs`. It:

- Takes an internal port (`ILabResultProvider`).
- Translates external types to internal DTOs **at the seam**.
- Never lets external types leak into the slice or domain.

## File-on-file rule

If you write a new `.cs` file, it goes in exactly one of:

- A slice (`Features/<Aggregate>/<Verb><Aggregate>.cs`).
- An entity (`Shared/Entities/<Entity>.cs`).
- A repository (`Shared/Repositories/{I<Entity>,<Entity>}Repository.cs`).
- A service / adapter (`Shared/Services/<Service>.cs`).
- A `DbContext` or configuration (`Shared/Data/...`).
- An error catalog (`Shared/Errors/<Module>Errors.cs`).
- A DI extension (`Extensions/<Module>ModuleExtensions.cs`).
- A test (`tests/HealixaCare.Tests/...`).

If your new file doesn't fit any of these, ask whether the file is necessary at all.

## Sanity check before merging

- [ ] My handler doesn't import from `Shared.Infrastructure`.
- [ ] My entity doesn't import from MediatR, ASP.NET Core, or EF Core (it can use `Microsoft.EntityFrameworkCore.Metadata.Builders` only in its `IEntityTypeConfiguration<>`).
- [ ] My port is named for capability, not technology.
- [ ] Nothing outside the composition root references `Shared.Infrastructure`.
- [ ] A new `using` from `Modules.<X>` inside `Modules.<Y>` is forbidden.
