---
description: Generate a new vertical slice (Endpoint + Command/Query + Validator + Handler + Response) inside an existing module.
argument-hint: <Module> <Verb><Entity>  [e.g., Patients CreateAppointment]
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(dotnet build:*)
---

# /create-feature

Create one new vertical slice in an existing module.

## Inputs

`$ARGUMENTS` — `<Module> <Verb><Entity>` (e.g., `Patients CreateAppointment`).

If the user passed only `<Verb><Entity>`, infer the module from the entity if you can find it; otherwise stop and ask.

## Steps

1. **Locate the module folder**: `src/Modules/<Module>/HealixaCare.Modules.<Module>/`. If it doesn't exist, stop — direct the user to `/generate-module` first.
2. **Locate the aggregate folder**: `Features/<Aggregate>/`. If it doesn't exist, create it.
3. **Read a sibling slice as a template**:
   - For commands: [`Features/Patients/CreatePatient.cs`](../../src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/CreatePatient.cs)
   - For queries (paged list): [`Features/Patients/GetAllPatients.cs`](../../src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/GetAllPatients.cs)
   - For queries (single): [`Features/Patients/GetPatientById.cs`](../../src/Modules/Patients/HealixaCare.Modules.Patients/Features/Patients/GetPatientById.cs)
4. **Check for required ports**: open `Shared/Repositories/I<Aggregate>Repository.cs` and confirm the method(s) you need exist. If not, list what's missing and ask before adding to the interface.
5. **Generate the slice file** at `Features/<Aggregate>/<Verb><Aggregate>.cs`, following [.claude/rules/vertical-slice.md](../rules/vertical-slice.md):
   - Endpoint: `internal sealed`, `ISlice`, proper route, `RequireAuthorization()` unless told otherwise, `Produces<>()` for success + failure.
   - Command/Query: `public sealed record`.
   - Validator: `internal sealed`, sync rules only.
   - Handler: `internal sealed`, primary constructor, port dependencies.
   - Returns `Result<T>` on commands; queries may return the DTO directly when failure is impossible.
6. **Build**: run `dotnet build src/Modules/<Module>/HealixaCare.Modules.<Module>/HealixaCare.Modules.<Module>.csproj`. Fix any compile error before reporting done.
7. **Summary**: report the file path, the route, and whether you needed to add new repository methods.

## Outputs

- One new `.cs` file under `Features/<Aggregate>/`.
- Maybe one edited `I<Aggregate>Repository.cs` + `<Aggregate>Repository.cs` if a new repo method was needed.
- A successful build.

## Don't

- Don't add a new controller. The endpoint is `ISlice`.
- Don't reference another module's project.
- Don't add a new generic abstraction. If you can't find a port, ask before inventing one.
- Don't skip `Produces<>()`. Don't skip `RequireAuthorization()` without a comment.
