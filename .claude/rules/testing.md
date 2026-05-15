# Rule — Testing

## 1. Stack

- **xUnit** for runner.
- **FluentAssertions** for readable assertions (`result.IsSuccess.Should().BeTrue()`).
- **NSubstitute** for mocks.
- One test project: `tests/HealixaCare.Tests/`.

## 2. What we test, in priority order

1. **Domain invariants** — every public method on every aggregate that has a precondition.
2. **Handlers (happy path + error path)** — each slice's handler. Mock repositories and services with NSubstitute.
3. **Pipeline behaviors** — validation maps to `ValidationResult.WithErrors`, transaction commits on success and rolls back on exception, caching keys are stable.
4. **Validators** — at least one test per `Rule`, both pass and fail.
5. **Repositories (integration)** — against a real SQL Server in CI (or LocalDB) for the queries that have non-trivial SQL.
6. **End-to-end smoke** — `WebApplicationFactory<TStartup>` against an in-memory test host. One per critical user flow (login, create patient, create appointment).

We do **not** chase coverage targets. We chase "every business rule has a failing test that would catch its regression".

## 3. Test naming and structure

```csharp
public class CreatePatientHandlerTests
{
    [Fact]
    public async Task Handle_returns_failure_when_mrn_exists()
    {
        // Arrange
        var repo = Substitute.For<IPatientRepository>();
        repo.ExistsByMrnAsync("M001", Arg.Any<CancellationToken>()).Returns(true);

        var sut = new CreatePatientHandler(repo, Substitute.For<IUnitOfWork>(), CurrentUserStub());

        // Act
        var result = await sut.Handle(NewCommand("M001"), CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(PatientsErrors.Patient.MrnExists);
    }
}
```

- **One assertion target per test.** Multiple `.Should()` chained on the same result is fine; multiple unrelated assertions is a flag.
- **AAA layout** (Arrange / Act / Assert) — visible structure, not commented.
- **Test name**: `Method_returns_X_when_Y` or `Method_throws_X_when_Y`. Snake_case is allowed for readability in test names.
- **No shared mutable state** between tests. Each test sets up its own world.

## 4. Mocking discipline

- Mock the **port**, not the adapter. Mock `IPatientRepository`, never `DbContext`.
- **No mocks of MediatR** unless testing the pipeline itself.
- **No mocks of `Result<T>`** — construct it directly.
- **Don't verify call counts** unless the count is the contract (e.g., "transaction commits exactly once").

## 5. Integration tests

- Live under `tests/HealixaCare.Tests/Integration/`.
- Use a **fixture** (xUnit `IClassFixture<>`) that spins up a `WebApplicationFactory` with a SQL Server connection string from CI env vars (`HEALIXACARE_TEST_CONN`).
- **Reset state per test** — either a transactional rollback in fixture, or a per-test database via DbContext's `EnsureDeleted`/`Migrate`.
- Mark slow tests with `[Trait("Category", "Integration")]` so they can be filtered (`dotnet test --filter Category!=Integration`).

## 6. Frontend tests

- **Vitest** runner. `npm test`.
- Component tests: render the standalone component with `provideRouter([])`, `provideHttpClientTesting()`, etc.
- Service tests: assert against `HttpTestingController`.
- A page-level test for every feature's main view (`patients-list`, `patient-detail`).

## 7. Anti-patterns

- **Testing internals.** If a test breaks every time you refactor without changing behavior, it's testing the wrong thing.
- **Brittle string matching.** Assert on structured error codes (`Error.Code`), not on error description text.
- **`Thread.Sleep` in tests.** Use proper async waits.
- **Tests that depend on test order.** xUnit runs in parallel — assume it.
- **A test class without a single failing test before the implementation.** Write the failing test first.

## 8. Build gates

- CI runs `dotnet test` and fails the build on any red test.
- A PR is mergeable only if the test suite is green and no new untested public business rule is introduced.

## 9. Review checklist

- [ ] Every new slice has at least: happy-path handler test + one failure-path handler test.
- [ ] Every new domain method that throws `DomainException` has a test.
- [ ] Validators have at least one pass + one fail test per critical rule.
- [ ] Integration tests touch the real DB only when SQL semantics matter.
- [ ] No `Thread.Sleep`, no shared state, no test-order dependency.
