---
name: testing-strategy
description: Use when writing tests, deciding what to test, or planning test coverage for a new feature. Trigger on "write tests for X", "how do I test Y", "what's missing in test coverage", "add a test".
---

# Testing Strategy

## Authority

[.claude/rules/testing.md](../../rules/testing.md) — read sections 1–8.

## What to test, in order of priority

1. **Domain invariants** in aggregate factory methods (`Patient.Create` throws on empty MRN → test it).
2. **Handler happy path + each failure branch** (success, MRN exists, not found, conflict).
3. **Pipeline behaviors** when adding or modifying a behavior.
4. **Validators** — at least one pass + one fail per critical rule.
5. **Repositories with non-trivial SQL** — integration test against real SQL Server.
6. **End-to-end smoke** for critical user flows.

## Test file structure

```
tests/HealixaCare.Tests/
├── Modules/
│   ├── Patients/
│   │   ├── Features/
│   │   │   └── Patients/
│   │   │       ├── CreatePatientHandlerTests.cs
│   │   │       └── CreatePatientValidatorTests.cs
│   │   └── Domain/
│   │       └── PatientTests.cs
│   └── Auth/
│       └── ...
├── Behaviors/
│   ├── ValidationBehaviorTests.cs
│   └── TransactionBehaviorTests.cs
├── Integration/
│   ├── Fixtures/
│   │   └── TestWebAppFactory.cs
│   └── Patients/
│       └── CreatePatientEndpointTests.cs
└── EntityTests.cs, ResultTests.cs   (existing)
```

## Handler test recipe

```csharp
public class CreatePatientHandlerTests
{
    private static CreatePatientCommand NewCmd(string mrn = "M001") => new(
        mrn, "Ada", "Lovelace", new DateTime(1985, 1, 1), "F",
        null, null, null, null, null, null, null, null, null, null, null, null, null, null);

    private static ICurrentUserService CurrentUserStub(int userId = 42)
    {
        var s = Substitute.For<ICurrentUserService>();
        s.UserId.Returns(userId);
        return s;
    }

    [Fact]
    public async Task Returns_failure_when_mrn_already_exists()
    {
        var repo = Substitute.For<IPatientRepository>();
        repo.ExistsByMrnAsync("M001", Arg.Any<CancellationToken>()).Returns(true);
        var uow = Substitute.For<IUnitOfWork>();

        var sut = new CreatePatientHandler(repo, uow, CurrentUserStub());

        var result = await sut.Handle(NewCmd(), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(PatientsErrors.Patient.MrnExists);
        await repo.DidNotReceive().AddAsync(Arg.Any<Patient>(), Arg.Any<CancellationToken>());
        await uow.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Persists_and_returns_id_on_success()
    {
        var repo = Substitute.For<IPatientRepository>();
        repo.ExistsByMrnAsync("M001", Arg.Any<CancellationToken>()).Returns(false);
        var uow = Substitute.For<IUnitOfWork>();

        var sut = new CreatePatientHandler(repo, uow, CurrentUserStub());

        var result = await sut.Handle(NewCmd(), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        await repo.Received(1).AddAsync(Arg.Any<Patient>(), Arg.Any<CancellationToken>());
        await uow.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
```

## Validator test recipe

```csharp
public class CreatePatientValidatorTests
{
    private readonly CreatePatientValidator _sut = new();

    [Theory]
    [InlineData("")]
    [InlineData("   ")]
    public void Fails_when_mrn_missing(string mrn)
    {
        var result = _sut.Validate(NewCmd(mrn: mrn));
        result.IsValid.Should().BeFalse();
        result.Errors.Should().Contain(e => e.PropertyName == nameof(CreatePatientCommand.MRN));
    }

    [Fact]
    public void Passes_with_valid_input()
    {
        var result = _sut.Validate(NewCmd());
        result.IsValid.Should().BeTrue();
    }
}
```

## Domain invariant test recipe

```csharp
public class PatientTests
{
    [Fact]
    public void Create_throws_when_mrn_is_empty()
    {
        Action act = () => Patient.Create("", "Ada", "Lovelace", new DateTime(1985,1,1), "F",
            null, null, null, null, null, null, null, null, null, null, null, null, null, null, createdBy: 1);

        act.Should().Throw<DomainException>().WithMessage("*MRN*");
    }
}
```

## Pipeline behavior test recipe

```csharp
public class ValidationBehaviorTests
{
    public sealed record FakeCmd(string Name) : ICommand<Result<int>>;
    public sealed class FakeValidator : AbstractValidator<FakeCmd>
    {
        public FakeValidator() { RuleFor(x => x.Name).NotEmpty(); }
    }

    [Fact]
    public async Task Short_circuits_when_validation_fails()
    {
        var sut = new ValidationBehavior<FakeCmd, Result<int>>(new[] { new FakeValidator() });
        var handlerCalled = false;

        var result = await sut.Handle(new FakeCmd(""), () => { handlerCalled = true; return Task.FromResult(Result.Success(0)); }, CancellationToken.None);

        handlerCalled.Should().BeFalse();
        result.IsFailure.Should().BeTrue();
    }
}
```

## Integration test recipe

Set up `WebApplicationFactory<Program>` with a test connection string, and exercise the real HTTP pipeline:

```csharp
public class CreatePatientEndpointTests : IClassFixture<TestWebAppFactory>
{
    private readonly HttpClient _client;
    public CreatePatientEndpointTests(TestWebAppFactory f) { _client = f.CreateAuthorizedClient(); }

    [Fact]
    public async Task POST_creates_patient_and_returns_id()
    {
        var resp = await _client.PostAsJsonAsync("/api/patients", new { MRN = "INT-001", FirstName = "Test", LastName = "Patient", DateOfBirth = "1990-01-01", Gender = "M" });
        resp.StatusCode.Should().Be(HttpStatusCode.OK);
        (await resp.Content.ReadFromJsonAsync<int>()).Should().BeGreaterThan(0);
    }
}
```

- Trait integration tests so they can be skipped in fast loops: `[Trait("Category", "Integration")]`.
- Reset state between tests — transactional rollback or per-test DB.

## Anti-patterns

- Asserting on error description text (brittle). Assert on `Error.Code`.
- Mocking `DbContext`. Mock the repository port.
- One test class with 20 tests testing different methods. Split per method/use case.
- `Thread.Sleep` to "wait for async". Always `await` properly.
- Tests that pass in isolation and fail in parallel. Likely shared state.

## Coverage philosophy

We don't optimize for a coverage number. We optimize for "every business rule has a test that would catch a regression of that rule". A handler with a single happy-path test is suspicious if the handler has branches; a handler with one test per branch is correctly tested.
