# Rules — index

Authoritative coding rules for HealixaCare. CLAUDE.md links here; agents and commands cite specific rules.

| File | Use when |
|---|---|
| [coding-standards.md](coding-standards.md) | Naming, error handling, layering, what we deliberately don't do |
| [vertical-slice.md](vertical-slice.md) | Creating or reviewing any feature file |
| [modular-monolith.md](modular-monolith.md) | Anything crossing module boundaries; new modules; migrations |
| [angular-standards.md](angular-standards.md) | Any Angular code |
| [sql-optimization.md](sql-optimization.md) | EF Core queries, indexes, migrations, slow-query debugging |
| [api-conventions.md](api-conventions.md) | Endpoint shape, status codes, request/response DTOs |
| [testing.md](testing.md) | Writing tests; deciding what to test |
| [security.md](security.md) | Anything touching auth, secrets, PII, or external input |

Rules override general best-practice instincts. When a rule conflicts with something you read elsewhere, the rule wins inside this repo.
