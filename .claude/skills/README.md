# Skills — index

Skills are AI-invokable, self-contained playbooks. Each one tells the assistant **when** to use it, **what** the conventions are, and **how** to generate or modify code that follows them.

| Skill | Trigger |
|---|---|
| [vertical-slice-generation](vertical-slice-generation/SKILL.md) | Creating or modifying any feature file (Endpoint + Command/Query + Validator + Handler + Response) |
| [modular-monolith-boundaries](modular-monolith-boundaries/SKILL.md) | Cross-module references, integration events, new modules, microservice extraction |
| [cqrs-patterns](cqrs-patterns/SKILL.md) | Commands vs queries, MediatR behaviors, markers (`ITransactional`, `ICacheable`), error catalogs |
| [angular-ui-generation](angular-ui-generation/SKILL.md) | Any Angular component, form, list, route, service |
| [sql-optimization](sql-optimization/SKILL.md) | Slow queries, index design, pagination, search, migrations |
| [testing-strategy](testing-strategy/SKILL.md) | Writing tests, deciding what to test |
| [clean-architecture](clean-architecture/SKILL.md) | Where does X go, ports vs adapters, what belongs in Shared.* |
| [design-patterns](design-patterns/SKILL.md) | Considering a GoF pattern; deciding if a pattern earns its place |

Each skill cites the rule(s) it relies on. Rules in `.claude/rules/` are authoritative; skills are the operational guidance for applying them.
