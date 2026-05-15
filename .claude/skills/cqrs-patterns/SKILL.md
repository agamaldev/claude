---
name: cqrs-patterns
description: Use when designing commands, queries, handlers, MediatR behaviors, or pipeline customization. Trigger on phrases like "should this be a command or query", "add a behavior", "how do I cache this query", "how do I make this transactional".
---

# CQRS Patterns

## Authority

- [.claude/rules/vertical-slice.md](../../rules/vertical-slice.md) for slice shape.
- [.claude/rules/coding-standards.md](../../rules/coding-standards.md) for naming.

## Command vs Query — the test

| If… | It's a |
|---|---|
| It changes state, even slightly | **Command** |
| It returns data and has no side effects | **Query** |
| It returns data **and** updates a "last accessed" field | Command. The update is a side effect. |
| It computes something derived without persisting | Query |
| It triggers a notification | Command |

Never mix. A "GetAndIncrementCounter" is a command.

## Command anatomy

```
public sealed record <Verb><Aggregate>Command(...)
    : ICommand<Result<TPayload>>           // <-- failure-possible
    , ITransactional                       // <-- DB writes wrapped in transaction
```

- **Return type**:
  - `ICommand<Result<int>>` when it returns an id.
  - `ICommand<Result>` when it returns nothing meaningful (use `Result.Success()`).
  - `ICommand<Result<TDto>>` when it returns a projected DTO.
- **Markers**:
  - `ITransactional` — writes must opt in. Reads never do.
  - Implementing both `ICommand<>` and `ICacheable` is **forbidden**.

## Query anatomy

```
public sealed record <Verb><Aggregate>Query(...)
    : IQuery<Result<TPayload>>             // <-- if failure-possible (e.g., NotFound)
       or
    : IQuery<TPayload>                     // <-- if always succeeds (paged list returning empty page)
    , ICacheable                           // <-- opt-in caching
```

- **`Result<T>` for queries that can fail** (e.g., `GetById` → `NotFound`).
- **Plain `T` for queries that always succeed** (e.g., paged list where empty is a valid result).
- **`ICacheable` requires**: deterministic output for a given input, no PII keying, expiry policy decided.

## MediatR pipeline — order and effect

Registered in `Shared.Infrastructure/DependencyInjection.cs`. Order matters:

```
1. LoggingBehavior            — entry/exit, correlation id, timing
2. ValidationBehavior         — runs FluentValidation; returns ValidationResult<T> on failure (no handler call)
3. TransactionBehavior        — opens a DB transaction if request : ITransactional
4. ExceptionHandlingBehavior  — translates uncaught exceptions to Result.Failure
5. CachingBehavior            — checks cache before handler; populates on success if request : ICacheable
6. Handler runs
```

**Implications**:
- ValidationBehavior runs **before** TransactionBehavior — invalid requests don't open a transaction.
- CachingBehavior runs **after** ExceptionHandling — a failed handler doesn't poison the cache.
- ITransactional + ICacheable on the same request: nonsensical. The validation rejects this combination at startup.

## Adding a new behavior

When justified by a cross-cutting concern that ≥ 3 slices already need:

1. Create `Shared.Abstractions/Behaviors/<Name>Behavior.cs` implementing `IPipelineBehavior<TRequest, TResponse>`.
2. Register in `AddMediatRBehaviors(...)` in the correct order.
3. Use a marker interface (`I<Concern>`) to opt slices in, rather than running on every request.
4. Write a test in `tests/HealixaCare.Tests/Behaviors/` covering: opt-in case, opt-out case, exception case.

**Don't add a behavior for**: logging individual fields (use structured logging), authorization (use `RequireAuthorization` policies), tenant filtering (use global query filter).

## Caching keys

`CachingBehavior` derives a key from the request type + serialized payload. Rules:

- Keys must fit in 512 chars (config in `AddHybridCaching`).
- Payload must be JSON-serializable deterministically — no `DateTime.Now`, no `Guid.NewGuid()` in the request.
- Don't cache requests that include user identity in the payload — the user comes from `ICurrentUserService`, not the command.

## Transaction scope

- One handler = one transaction = one aggregate mutation = one `SaveChangesAsync`.
- Multi-aggregate mutations in one slice: avoid. If unavoidable, the `TransactionBehavior` covers it.
- Cross-module mutations: never in one transaction. Use integration events.

## Error catalog

Each module owns its `<Module>Errors` static class:

```csharp
namespace HealixaCare.Modules.Patients.Shared.Errors;

public static class PatientsErrors
{
    public static class Patient
    {
        public static readonly Error MrnExists = new("Patient.MrnExists", "A patient with that MRN already exists.");
        public static readonly Error NotFound = new("Patient.NotFound", "Patient not found.");
    }
}
```

- Code: `<Aggregate>.<Case>` — stable, machine-readable.
- Description: short, user-facing.
- **Don't** put exception messages here. This is the catalog of *expected* business outcomes.

## Pipeline test recipe

```csharp
[Fact]
public async Task ValidationBehavior_returns_validation_failure_without_calling_handler()
{
    var handler = Substitute.For<IRequestHandler<MyCommand, Result<int>>>();
    var validators = new[] { new MyValidator() }; // returns failure for empty Name
    var sut = new ValidationBehavior<MyCommand, Result<int>>(validators);

    var result = await sut.Handle(new MyCommand(Name: ""), () => Task.FromResult(Result.Success(0)), CancellationToken.None);

    result.Should().BeOfType<ValidationResult<int>>();
    await handler.DidNotReceive().Handle(Arg.Any<MyCommand>(), Arg.Any<CancellationToken>());
}
```

## Forbidden

- `mediator.Send` inside a handler (slices don't chain through MediatR).
- A behavior that calls `mediator.Send` (loops).
- A query handler that writes (always make it a command).
- A command that "queries" by returning a list (split into a query that runs after, or rethink).
