---
name: vertical-slice-generation
description: Use when generating, modifying, or reviewing a single-file CQRS slice (Endpoint + Command/Query + Validator + Handler + Response) inside a HealixaCare module. Trigger on requests like "add a CreateX endpoint", "add a query that returns Y", "I need an API for Z".
---

# Vertical Slice Generation

## When to invoke

Anything that creates or modifies a feature file under `src/Modules/<Module>/HealixaCare.Modules.<Module>/Features/<Aggregate>/`.

## Authority

This skill follows [.claude/rules/vertical-slice.md](../../rules/vertical-slice.md) and [.claude/rules/coding-standards.md](../../rules/coding-standards.md). Where this skill is silent, those rules apply.

## Inputs you need before generating

1. **Module** — which module owns the aggregate.
2. **Aggregate** — the root entity (e.g., `Patient`, `Appointment`).
3. **Operation** — `Create`, `Update`, `Delete`, `GetById`, `GetAll`, `Search`, `Export`, `Import`, custom.
4. **Auth** — `RequireAuthorization()` (default) or `AllowAnonymous` (requires explicit justification).
5. **Side effects** — does it write to DB? Then `ITransactional`. Does it cache? Then `ICacheable`.
6. **Failure modes** — what business errors can happen (`MrnExists`, `NotFound`, `Conflict`).

If any input is missing, **state your assumption** and proceed.

## Template — Command (write operation)

```csharp
using HealixaCare.Modules.<Module>.Shared.Entities;
using HealixaCare.Modules.<Module>.Shared.Errors;
using HealixaCare.Modules.<Module>.Shared.Repositories;
using HealixaCare.Shared.Abstractions.Commands;
using HealixaCare.Shared.Abstractions.Common;
using HealixaCare.Shared.Abstractions.Identity;
using HealixaCare.Shared.Abstractions.Persistence;
using HealixaCare.Shared.Abstractions.Slices;
using FluentValidation;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace HealixaCare.Modules.<Module>.Features.<Aggregate>;

internal sealed class <Verb><Aggregate>Endpoint : ISlice
{
    public void AddEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/<resource>",
            async ([FromBody] <Verb><Aggregate>Command command, IMediator mediator, CancellationToken ct) =>
            {
                var result = await mediator.Send(command, ct);
                return result.ToHttpResult();
            })
            .WithName("<Verb><Aggregate>")
            .WithTags("<Aggregate>s")
            .RequireAuthorization()
            .Produces<int>(StatusCodes.Status200OK)
            .Produces(StatusCodes.Status400BadRequest)
            .Produces(StatusCodes.Status409Conflict);
    }
}

public sealed record <Verb><Aggregate>Command(/* fields */) : ICommand<Result<int>>;

internal sealed class <Verb><Aggregate>Validator : AbstractValidator<<Verb><Aggregate>Command>
{
    public <Verb><Aggregate>Validator()
    {
        // sync rules only
    }
}

internal sealed class <Verb><Aggregate>Handler(
    I<Aggregate>Repository <aggregate>Repository,
    IUnitOfWork unitOfWork,
    ICurrentUserService currentUserService)
    : ICommandHandler<<Verb><Aggregate>Command, Result<int>>
{
    public async Task<Result<int>> Handle(<Verb><Aggregate>Command command, CancellationToken ct)
    {
        // 1. invariant lookups
        // 2. domain factory call / mutation
        // 3. persist
        await unitOfWork.SaveChangesAsync(ct);
        return Result.Success(/* id */);
    }
}
```

## Template — Query (paged list)

```csharp
using HealixaCare.Modules.<Module>.Shared.Repositories;
using HealixaCare.Shared.Abstractions.Common;
using HealixaCare.Shared.Abstractions.Queries;
using HealixaCare.Shared.Abstractions.Slices;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace HealixaCare.Modules.<Module>.Features.<Aggregate>;

internal sealed class GetAll<Aggregate>sEndpoint : ISlice
{
    public void AddEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/<resource>",
            async (int? page, int? pageSize, IMediator mediator, CancellationToken ct) =>
            {
                var query = new GetAll<Aggregate>sQuery(page ?? 1, pageSize ?? 20);
                var result = await mediator.Send(query, ct);
                return Results.Ok(result);
            })
            .WithName("GetAll<Aggregate>s")
            .WithTags("<Aggregate>s")
            .Produces<PagedResult<<Aggregate>Response>>(StatusCodes.Status200OK);
    }
}

public sealed record GetAll<Aggregate>sQuery(int Page, int PageSize) : IQuery<PagedResult<<Aggregate>Response>>;

public sealed record <Aggregate>Response(/* fields */);

internal sealed class GetAll<Aggregate>sHandler(I<Aggregate>Repository <aggregate>Repository)
    : IQueryHandler<GetAll<Aggregate>sQuery, PagedResult<<Aggregate>Response>>
{
    public async Task<PagedResult<<Aggregate>Response>> Handle(GetAll<Aggregate>sQuery query, CancellationToken ct)
    {
        var (items, totalCount) = await <aggregate>Repository.GetPagedAsync(query.Page, query.PageSize, ct);
        var responses = items.Select(x => new <Aggregate>Response(/* map */)).ToList();
        return new PagedResult<<Aggregate>Response>(responses, totalCount, query.Page, query.PageSize);
    }
}
```

## Generation checklist

- [ ] One file, named `<Verb><Aggregate>.cs`, placed under `Features/<Aggregate>/`.
- [ ] Endpoint route is `api/<resource>` (lowercase plural).
- [ ] Endpoint declares `Produces<>()` for success + at least one failure.
- [ ] `RequireAuthorization()` is present, or `AllowAnonymous` has a comment.
- [ ] Command/Query uses sealed record; Validator + Handler are internal sealed.
- [ ] Handler depends on ports only (repositories, services, `IUnitOfWork`, `ICurrentUserService`).
- [ ] Failures return `Result.Failure(<ModuleErrors>.X)`. Invariants throw `DomainException`.
- [ ] If write → caller adds `ITransactional` marker. If cacheable read → `ICacheable`.
- [ ] Required repository methods exist; if not, add them in `Shared/Repositories/` first.
- [ ] `dotnet build` is green.

## Common mistakes to avoid

- Adding a controller class. We use minimal-API endpoints via `ISlice`.
- Catching exceptions in the handler. Pipeline handles it.
- Calling `_dbContext.SaveChangesAsync` directly. Use `IUnitOfWork`.
- Doing async DB lookups inside FluentValidation. Do those in the handler.
- Mapping with AutoMapper. Map manually inside the handler — it's local and faster to read.
- Adding a generic `IRepository<T>`. Use a feature-named interface.
- Forgetting to register the new endpoint — `ISlice` auto-registers, but only if the class is in an assembly that calls `RegisterSlices`.
