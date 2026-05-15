# Rule — Vertical Slice Architecture

> Each feature is one self-contained file. This rule defines what "one slice" means and how to keep slices honest.

## 1. The contract

A feature file lives at:

```
src/Modules/<Module>/HealixaCare.Modules.<Module>/Features/<Aggregate>/<Verb><Aggregate>.cs
```

It contains, in this order:

1. `using` block (sorted, system namespaces first, then project, then third-party — matches `dotnet format` defaults).
2. `namespace HealixaCare.Modules.<Module>.Features.<Aggregate>;`
3. **Endpoint** — `internal sealed class <Verb><Aggregate>Endpoint : ISlice`
4. **Request** — `public sealed record <Verb><Aggregate>Command(...) : ICommand<Result<T>>` *or* `... : IQuery<Result<T>>`
5. **Response** — `public sealed record <Aggregate>Response(...)` (only if the response shape isn't a primitive)
6. **Validator** — `internal sealed class <Command>Validator : AbstractValidator<<Command>>`
7. **Handler** — `internal sealed class <Command>Handler(...) : ICommandHandler<<Command>, <Result>>` (primary constructor preferred)

Anything else **leaves the slice**:
- Shared entities → `Shared/Entities/`
- Shared error codes → `Shared/Errors/`
- DbContext + configurations → `Shared/Data/`
- Repositories → `Shared/Repositories/`
- Cross-slice helpers → only if used by ≥ 3 slices; otherwise inline.

## 2. Endpoint shape

```csharp
internal sealed class CreatePatientEndpoint : ISlice
{
    public void AddEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/patients",
            async ([FromBody] CreatePatientCommand command, IMediator mediator, CancellationToken ct) =>
            {
                var result = await mediator.Send(command, ct);
                return result.ToHttpResult();
            })
            .WithName("CreatePatient")
            .WithTags("Patients")
            .RequireAuthorization()
            .Produces<int>(StatusCodes.Status200OK)
            .Produces(StatusCodes.Status400BadRequest)
            .Produces(StatusCodes.Status409Conflict);
    }
}
```

Rules:
- One endpoint per slice. Multiple HTTP verbs on the same resource → multiple slices.
- `RequireAuthorization()` is the **default**. Anonymous endpoints (`AllowAnonymous`) require a comment explaining why.
- Every endpoint declares `Produces<TResponse>(200)` and `Produces(<failure code>)` for at least one failure.
- Use `result.ToHttpResult()` for `Result<T>` returns. Use `Results.Ok(...)` only for unwrapped results (queries that don't fail).

## 3. Handler shape

```csharp
internal sealed class CreatePatientHandler(
    IPatientRepository patientRepository,
    IUnitOfWork unitOfWork,
    ICurrentUserService currentUserService)
    : ICommandHandler<CreatePatientCommand, Result<int>>
{
    public async Task<Result<int>> Handle(CreatePatientCommand command, CancellationToken ct)
    {
        if (await patientRepository.ExistsByMrnAsync(command.MRN, ct))
            return Result.Failure<int>(PatientsErrors.Patient.MrnExists);

        var patient = Patient.Create(/* ... */, currentUserService.UserId);

        await patientRepository.AddAsync(patient, ct);
        await unitOfWork.SaveChangesAsync(ct);

        return Result.Success(patient.Id);
    }
}
```

Rules:
- Primary constructor injection. No `public Constructor(...)`.
- Handler depth: lookups → invariant checks → entity factory call → persist → return. If the body grows past ~40 lines, the slice is doing too much.
- Don't `try/catch` inside the handler — let `ExceptionHandlingBehavior` translate.
- Don't call `mediator.Send` from inside a handler. Slices don't chain through mediator.

## 4. Validator shape

```csharp
internal sealed class CreatePatientValidator : AbstractValidator<CreatePatientCommand>
{
    public CreatePatientValidator()
    {
        RuleFor(x => x.MRN).NotEmpty().MaximumLength(50);
        RuleFor(x => x.Email).EmailAddress().When(x => !string.IsNullOrEmpty(x.Email));
    }
}
```

Rules:
- Pure synchronous rules: length, presence, regex, range, enum membership.
- DB / cross-aggregate checks → in the handler, not the validator. Reasoning: validators run before the pipeline can open a transaction, and an async validator that hits the DB is a latency trap.

## 5. Marker interfaces

- `: ICommand<...>, ITransactional` → wraps the handler in a DB transaction via `TransactionBehavior`.
- `: IQuery<...>, ICacheable` → caches the query result via `CachingBehavior` (key must be stable across requests with the same payload).
- A query with `ICacheable` MUST be deterministic and side-effect-free.

## 6. When NOT to use a slice

- **Cron / background jobs.** Live under `BackgroundServices/` per module. They may call into a handler via `IMediator` from the worker.
- **WebSocket / SignalR endpoints.** Not yet adopted — add a separate "Hubs" folder when needed.
- **Pure utilities** (e.g., barcode generation). Live in `Shared/Services/` per module.

## 7. Slice review checklist

When reviewing or generating a slice:

- [ ] One file. One use case.
- [ ] Endpoint is `internal sealed`, command/response are `public sealed record`.
- [ ] `RequireAuthorization()` unless explicitly anonymous-with-justification.
- [ ] `Produces<>()` declared for success + at least one failure.
- [ ] Validator covers shape; handler covers business invariants.
- [ ] Handler depends on ports, not on `DbContext` directly.
- [ ] Returns `Result<T>` for failures; throws `DomainException` only for true invariants.
- [ ] No `TODO` left behind. No commented-out code.
- [ ] `dotnet build` passes; `dotnet format` is clean.
