# Agents — index

Specialized subagents. Dispatch with `Agent({ subagent_type: <name>, prompt: <task> })`.

| Agent | When |
|---|---|
| [backend-architect](backend-architect.md) | Design decisions on the .NET stack — module boundaries, slice shape, CQRS, persistence |
| [angular-expert](angular-expert.md) | Angular 21 design + review — signals, standalone, new control flow, RTL |
| [sql-optimizer](sql-optimizer.md) | EF Core query analysis, index design, slow-query diagnosis |
| [security-auditor](security-auditor.md) | OWASP, JWT, PII, secrets, tenant isolation, CORS |
| [code-reviewer](code-reviewer.md) | Default pre-merge review across all rules |

Agents are read-only by default (they do not edit unless explicitly asked). They cite the rule files in `.claude/rules/` and the skills in `.claude/skills/`.
