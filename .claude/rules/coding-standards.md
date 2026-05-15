# Rule — Coding Standards

> Authority: this file overrides general "best practice" instincts when they conflict. Defer to it.

## 1. C# — language conventions

- **C# 13 / .NET 10.** Use `file-scoped namespaces`, `required` members where they help, primary constructors for handlers and services.
- **`sealed` by default.** All concrete classes are `sealed` unless they're an abstract base. Validators, handlers, endpoints, repositories: `internal sealed`.
- **Records for DTOs, commands, queries, responses.** Records are `public sealed record`.
- **Nullable reference types are on.** No `!` suppression unless it's the EF Core navigation property pattern. Use `is null` / `is not null`.
- **Async all the way.** Every I/O method ends in `Async` and takes `CancellationToken`. No `.Result`, no `.Wait()`, no `async void` except event handlers.
- **`var` everywhere** the type is obvious from the right-hand side. Explicit type for primitives only when ambiguous.
- **Expression-bodied members** for one-liners (handlers, factory methods, simple guards).
- **Pattern matching > if-chains.** Use `switch` expressions where it shortens the code.
- **No `dynamic`. No `object`.** No reflection at runtime except in DI bootstrap.

## 2. Layering

- A **Handler** depends on **repositories, services, `IUnitOfWork`, `ICurrentUserService`, `IOptions<T>`** — never on `HttpContext`, never on `DbContext` directly (unless it's the same module and a write transaction needs it).
- An **Endpoint** depends only on `IMediator` and request/response binding. No business logic in endpoints.
- A **Validator** depends on nothing except FluentValidation primitives. Cross-record async checks are allowed but rare; prefer handler-level checks for DB lookups.
- An **Entity** depends on nothing except `Shared.Domain`. Domain rules live in the entity via factory methods + `DomainException`.

## 3. Error handling

- Business failures → `Result<T>.Failure(error)` where `error` is a static `Error` from the module's `Errors` folder.
- Domain invariants → `throw new DomainException("...")`. Caught by `ExceptionHandlingBehavior`, mapped to 400.
- Unknown / infrastructure errors → let them bubble. Pipeline behavior logs and translates to 500.
- **Never** `catch (Exception)` in handlers. Catch the specific type or don't catch at all.
- **Never** use exceptions for expected-but-failure outcomes (not found, conflict, etc.). Those are `Result.Failure`.

## 4. Naming

| Kind | Convention | Example |
|---|---|---|
| Module project | `HealixaCare.Modules.<Name>` | `HealixaCare.Modules.Patients` |
| Module API host | `HealixaCare.Modules.<Name>.Api` | `HealixaCare.Modules.Auth.Api` |
| Feature file | `<Verb><Entity>.cs` | `CreatePatient.cs`, `GetAllPatients.cs` |
| Endpoint class | `<Verb><Entity>Endpoint` | `CreatePatientEndpoint` |
| Command | `<Verb><Entity>Command` | `CreatePatientCommand` |
| Query | `Get<...>Query` / `Search<...>Query` | `GetAllPatientsQuery` |
| Validator | `<Command>Validator` | `CreatePatientValidator` |
| Handler | `<Command>Handler` / `<Query>Handler` | `CreatePatientHandler` |
| Response | `<Entity>Response` or `<Verb><Entity>Response` | `PatientResponse`, `LoginResponse` |
| Repo interface | `I<Entity>Repository` | `IPatientRepository` |
| Repo class | `<Entity>Repository` | `PatientRepository` |
| Error static | `<Module>Errors.<Aggregate>.<Case>` | `PatientsErrors.Patient.MrnExists` |

**Entity primary key**: prefer plain `Id` (inherited from `Entity<TKey>`). The existing duplicate fields `Patient_ID`, `User_ID` are tolerated in legacy entities but **not added to new entities**.

## 5. Project references

- Module business project → may reference `Shared.Abstractions`, `Shared.Domain`, `Shared.Infrastructure`.
- Module business project → **MUST NOT** reference another module's project.
- Module `.Api` project → references its module + every shared project. Today, `Auth.Api` exceptionally references all module projects because it's the composition root.
- Cross-module communication → publish/handle `IntegrationEvent` types declared in `Shared.Abstractions/IntegrationEvents`.

## 6. SOLID, applied here

- **S** — one slice = one use case. Don't bolt a second responsibility on.
- **O** — pipeline behaviors are the extension point. Add a behavior, don't modify a handler to add cross-cutting concerns.
- **L** — `Result<T>` is invariant in its success type. Don't bypass it via inheritance tricks.
- **I** — interface per use case (`IPatientRepository.ExistsByMrnAsync` etc.), not god interfaces.
- **D** — handlers take ports (`IPatientRepository`, `ICurrentUserService`), never adapters (`DbContext`, `HttpContext`).

## 7. What we deliberately do NOT do

- Generic repository (`IRepository<T>`) as a default — use only as a base class for specific repos that genuinely benefit.
- AutoMapper. Map manually in the handler. It's local, explicit, faster.
- A separate Application/Domain/Infrastructure project per module. Vertical slice keeps the slice together; the module is the unit of isolation, not the layer.
- DDD ceremony (value objects, domain events) unless a slice genuinely needs it.
- Service classes named `<Thing>Service` that wrap a handler. The handler IS the service.

## 8. Comments

- Default: no comments. Names carry the meaning.
- Allowed: `// Why:` comments explaining a non-obvious constraint, workaround, or invariant.
- Forbidden: comments that restate the code (`// increment counter`), TODO with no owner, dead code blocks left "for later".

## 9. Formatting

- `dotnet format` is authoritative.
- 4-space indent in C#, 2-space in TS/JSON/MD/YAML.
- Line length: aim for ≤ 120 chars, hard cap at 160.
- File ends with a single trailing newline.
