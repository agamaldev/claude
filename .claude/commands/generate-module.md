---
description: Scaffold a brand-new module (HealixaCare.Modules.<Name> + optional .Api) with the standard folders, DI bootstrap, and one sample slice.
argument-hint: <ModuleName> [--with-api]
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(dotnet build:*)
---

# /generate-module

Create a new modular-monolith module with the project's conventions baked in.

## Inputs

`$ARGUMENTS` — `<ModuleName>` (PascalCase, e.g., `Pharmacy`). Optional `--with-api` to also create the `.Api` host (rarely needed; today only `Auth.Api` is the live host).

## Steps

1. **Confirm the name** — must be PascalCase, must not collide with existing modules.
2. **Create the project layout**:
   ```
   src/Modules/<Name>/HealixaCare.Modules.<Name>/
   ├── HealixaCare.Modules.<Name>.csproj
   ├── Extensions/
   │   └── <Name>ModuleExtensions.cs
   ├── Features/
   │   └── <Name>/                 # one aggregate folder as a starting point
   │       └── Get<Name>ById.cs    # sample slice
   └── Shared/
       ├── Data/
       │   ├── <Name>DbContext.cs
       │   └── Configurations/
       ├── Entities/
       │   └── <Name>.cs
       ├── Errors/
       │   └── <Name>Errors.cs
       └── Repositories/
           ├── I<Name>Repository.cs
           └── <Name>Repository.cs
   ```
3. **Csproj** references: `Shared.Abstractions`, `Shared.Domain`, `Shared.Infrastructure`. SDK = `Microsoft.NET.Sdk`. Target framework matches the rest (`net10.0`).
4. **`<Name>ModuleExtensions.cs`** — copy the shape from [`AuthModuleExtensions.cs`](../../src/Modules/Auth/HealixaCare.Modules.Auth/Extensions/AuthModuleExtensions.cs):
   - `RegisterSlices(assembly)`
   - `AddMediatR(...)`
   - `AddValidatorsFromAssembly(assembly, includeInternalTypes: true)`
   - `AddDbContext<<Name>DbContext>` with connection string `"<Name>Db"` (fallback `"DefaultConnection"`)
   - `AddAllRepositories(assembly)`
   - `AddScoped<UnitOfWork>`
5. **`<Name>DbContext.cs`** — inherits `DbContext`, takes `DbContextOptions<<Name>DbContext>`, declares `DbSet<<Name>>`, configures default schema `[<Name>]` in `OnModelCreating`.
6. **Sample slice** — a simple `Get<Name>ByIdQuery` to show the pattern works.
7. **Wire the module into the composition root** — add `using HealixaCare.Modules.<Name>.Extensions;` and `builder.Services.Add<Name>Module(builder.Configuration);` in [`Program.cs`](../../src/Modules/Auth/HealixaCare.Modules.Auth.Api/Program.cs).
8. **Add the new project to** [`HealixaCare.slnx`](../../HealixaCare.slnx) — XML element under `/src/Modules/<Name>/`.
9. **`appsettings.json`** — add the `"<Name>Db"` connection string entry (default same DB as others).
10. **Build**: `dotnet build HealixaCare.slnx`. Fix anything red before reporting done.

## Outputs

- A new module project that builds.
- A wired composition root that boots successfully.
- One sample slice exercising the full pipeline.

## Don't

- Don't add an `.Api` host unless `--with-api` was passed.
- Don't add a project reference to another module.
- Don't pre-create slices for hypothetical features.
- Don't change shared abstractions to "make room" for the new module.
