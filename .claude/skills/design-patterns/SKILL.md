---
name: design-patterns
description: Use when considering a design pattern (Factory, Strategy, Decorator, Specification, etc.) for a feature, refactor, or shared abstraction. Trigger on "should I use a factory here", "decorator pattern for X", "specification pattern", "command pattern", "feature flag pattern".
---

# Design Patterns — When to use, when to skip

## Default stance

**Don't use a pattern unless you can name three concrete problems it solves in this codebase, today.** Patterns are tools, not goals. The cost is indirection; the benefit must outpace that cost.

A junior reading your code six months from now is the audience. If the pattern makes their life harder, drop it.

## Patterns already in use

| Pattern | Where | Why it earns its place |
|---|---|---|
| **Mediator** | MediatR + `ICommand`/`IQuery` | Decouples endpoint from handler; enables pipeline behaviors |
| **Pipeline / Chain of Responsibility** | `IPipelineBehavior<,>` (Logging, Validation, Transaction, Exception, Caching) | One place for cross-cutting concerns; opt-in via marker interfaces |
| **Result (Either)** | `Result<T>` | Errors as values, not exceptions; explicit control flow |
| **Factory method** | `Patient.Create(...)`, `RefreshToken.Create(...)` | Enforce invariants at construction; hide the constructor |
| **Repository** | `I<Entity>Repository` per aggregate | Hide EF specifics; let handlers test with mocks |
| **Unit of Work** | `IUnitOfWork` per module | One commit point per slice |
| **Specification** | NOT currently used | We don't need it yet — direct LINQ in repos is clearer |
| **Singleton (DI)** | `JwtTokenService`, `HybridCacheService` | Stateless services |

## Patterns to reach for next, with thresholds

### Factory method (already in use — extend as needed)

**Threshold:** the entity has any invariant.

**Use it for:** every aggregate root's primary creation path. Constructor `private`, public `static Create(...)`. Throws `DomainException` on invariant violation.

### Strategy

**Threshold:** ≥ 3 implementations of "the same thing" that vary by configuration or runtime input.

**Examples that would qualify:**
- Multiple payment gateways (Stripe, PayMob, Fawry).
- Multiple notification channels (SMS, email, push).

**Don't use it for:** branching on an enum once.

### Decorator

**Threshold:** the wrapped operation can be wrapped multiple times for orthogonal concerns AND ≥ 3 wrappers exist.

**Where it fits here:** `ICacheService` could be decorated with logging, metrics, fallback — but the easier path is a `IPipelineBehavior<,>`. Prefer pipeline behaviors over decorators.

### Specification

**Threshold:** repository methods explode beyond ~6 variants of "find by …" AND those variants compose.

**Symptom:** `IPatientRepository` grows `GetByMrn`, `GetActive`, `GetByTenant`, `GetActiveByTenant`, `GetActiveByCity`, `GetActiveByCityByTenant` …

**Resolve:** introduce a `Specification<Patient>` that composes predicates. Today we don't have this problem; don't pre-build it.

### Command pattern (the classic GoF, not MediatR)

**Threshold:** undo/redo or queued/replayable operations.

**Use case here:** none today. We have MediatR commands, which is a different beast.

### Feature flag

**Threshold:** a feature needs to ship before it's enabled.

**Implementation:** `IFeatureManager` (Microsoft.FeatureManagement) reading from `appsettings.json`. Gate at the endpoint via a small attribute / behavior. Don't gate inside the handler — make the gating visible at the boundary.

### Observer (in-process)

**Threshold:** ≥ 2 modules need to react to the same event.

**Implementation:** `INotification` + `INotificationHandler<T>` via MediatR. We already use this pattern for integration events.

## Patterns to actively avoid

| Pattern | Why |
|---|---|
| Generic Repository (`IRepository<T>`) as the default | Hides domain intent, leaks EF concepts, makes testing weirder. Use named repos. |
| Service Locator | Defeats DI. If you find yourself doing `serviceProvider.GetService<T>()` outside of DI bootstrap, refactor. |
| God interface (one `IPatientService` with 50 methods) | Replace with feature-named ports or use the repo directly. |
| Abstract base class for "polymorphism we might need" | YAGNI. Add it when ≥ 3 subclasses exist. |
| Inheritance-based DTOs | Composition over inheritance. Records can compose other records. |
| Anemic domain + service classes that own the rules | We use rich aggregates with factories + invariants. |

## Refactoring to a pattern

Don't refactor toward a pattern preemptively. Refactor when:

1. The third concrete case appears (the "rule of three").
2. A bug is repeatedly caused by missing abstraction.
3. A test is impossible to write because of coupling.

Until then, three similar code blocks is fine. A premature factory is not.

## Pattern review checklist

When considering or reviewing a pattern introduction:

- [ ] I can name 3 concrete current problems it solves.
- [ ] It replaces code, not adds to it.
- [ ] A reader who doesn't know this pattern can still follow the code.
- [ ] The name of the abstraction is about capability, not the pattern itself (`IEmailSender`, not `EmailStrategy`).
- [ ] I'm not adding it to a single use case "in case we need more later".
