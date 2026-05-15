---
name: modular-monolith-boundaries
description: Use when working across module boundaries, designing integration events, adding a new module, or auditing cross-module references. Trigger on phrases like "Patients needs to know X from Billing", "publish an event when…", "share data between modules", "extract module to microservice".
---

# Modular Monolith Boundaries

## When to invoke

- Any code that imports a type from one module into another.
- Designing or implementing integration events.
- Reviewing migrations that may touch a non-owning schema.
- Planning a microservice extraction from the current monolith.

## Authority

[.claude/rules/modular-monolith.md](../../rules/modular-monolith.md) — read all 7 sections.

## Decision tree: "Module A needs something from Module B"

```
Is the need actually about identity or current-user context?
├─ Yes → Use ICurrentUserService / a Shared.Abstractions port. STOP.
└─ No
   │
   Is it a "fire-and-forget" notification that B should react to?
   ├─ Yes → Define IntegrationEvent in Shared.Abstractions/IntegrationEvents.
   │        A publishes via IMediator/INotificationPublisher.
   │        B implements INotificationHandler<TEvent>.
   │        STOP.
   └─ No
      │
      Does A need to *read* something from B synchronously?
      ├─ Yes → Define a read-only port (e.g., IBillingLookup) in Shared.Abstractions.
      │        Implement in B's module. A consumes the port.
      │        Returns DTOs, never entities.
      │        STOP.
      └─ No → Stop and re-read the requirement.
              Almost always, "I need to call B from A" is wrong framing.
```

## Integration event recipe

1. **Define the event** in `src/Shared/HealixaCare.Shared.Abstractions/IntegrationEvents/<EventName>.cs`:

```csharp
namespace HealixaCare.Shared.Abstractions.IntegrationEvents;

public sealed record PatientRegistered(
    int PatientId,
    Guid PatientUuid,
    string MRN,
    DateTime OccurredAt) : INotification;
```

Naming: **past tense**, domain term, no module prefix.

2. **Publish from the producing module's handler**:

```csharp
internal sealed class CreatePatientHandler(
    IPatientRepository repo,
    IUnitOfWork uow,
    IPublisher publisher)
    : ICommandHandler<CreatePatientCommand, Result<int>>
{
    public async Task<Result<int>> Handle(...)
    {
        // ... create + save ...
        await publisher.Publish(new PatientRegistered(patient.Id, patient.Uuid, patient.MRN, DateTime.UtcNow), ct);
        return Result.Success(patient.Id);
    }
}
```

3. **Handle in the consuming module** under `Features/<Aggregate>/Reactions/<EventName>Handler.cs`:

```csharp
namespace HealixaCare.Modules.Billing.Features.Customers.Reactions;

internal sealed class CreateCustomerOnPatientRegistered(ICustomerRepository repo, IUnitOfWork uow)
    : INotificationHandler<PatientRegistered>
{
    public async Task Handle(PatientRegistered notification, CancellationToken ct)
    {
        // create a Customer record in Billing, idempotently
    }
}
```

4. **Idempotency**: handlers must be idempotent. Check existence before insert.
5. **Transactional boundary**: events published inside a handler fire within the same transaction (in-process today). Don't rely on at-least-once semantics across services until a broker is introduced.

## Read-only port recipe

When A needs to *read* something B owns, **synchronously**:

1. **Define the port** in `src/Shared/HealixaCare.Shared.Abstractions/<Domain>/<Port>.cs`:

```csharp
namespace HealixaCare.Shared.Abstractions.Patients;

public interface IPatientLookup
{
    Task<PatientSummary?> GetSummaryAsync(int patientId, CancellationToken ct);
}

public sealed record PatientSummary(int PatientId, string MRN, string FullName);
```

2. **Implement in the owning module** (`Patients`), register in `AddPatientsModule`:

```csharp
services.AddScoped<IPatientLookup, PatientLookup>();
```

3. **Consume in the other module** by injecting `IPatientLookup`. The consumer never sees the `Patient` entity, never sees `PatientsDbContext`.

## Audit checklist

- [ ] Module X has no `ProjectReference` to module Y in its `.csproj`.
- [ ] Module X has no `using HealixaCare.Modules.Y.*` outside of `Shared.Abstractions` (or, for the composition root only, the `Add<Y>Module` extension).
- [ ] No migration in X creates/alters a table outside X's schema.
- [ ] No raw SQL in X mentions a table that belongs to another module.
- [ ] Integration events are past-tense records in `Shared.Abstractions/IntegrationEvents`.
- [ ] Shared ports return DTOs, not entities.

## Microservice extraction readiness

A module is ready to extract when:

- It has its own `.Api` host (composition root) that boots without referencing other module projects.
- It has its own connection string and `DbContext` already.
- It publishes/consumes only via integration events or `Shared.Abstractions` ports.
- It has no shared transactional scope with other modules (each `Save` is its own transaction).

At that point, extraction means: (1) deploy the `.Api` separately, (2) replace in-process publisher with a broker, (3) replace direct port resolution with an HTTP/gRPC client.
