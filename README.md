# claude-arch

A drop-in **Claude Code workspace** for enterprise .NET + Angular projects built as a **modular monolith** with **vertical-slice CQRS**.

It contains:

- [`CLAUDE.md`](CLAUDE.md) — the single source of truth that Claude Code reads on every session. Project context, conventions, the AI workflow contract.
- [`.mcp.json`](.mcp.json) — MCP servers (filesystem, git, sqlserver, context7, playwright, fetch).
- [`ARCHITECTURE_RECOMMENDATIONS.md`](ARCHITECTURE_RECOMMENDATIONS.md) — sample architecture audit with a prioritized, non-breaking refactor plan. Replace with your own findings.
- [`.claude/`](.claude/) — the workspace itself:
  - [`settings.json`](.claude/settings.json) — permission allow/deny/ask lists + env vars.
  - [`rules/`](.claude/rules/) — 8 authoritative rule files (coding standards, vertical slice, modular monolith, Angular, SQL, API, testing, security).
  - [`commands/`](.claude/commands/) — 7 slash commands (`/create-feature`, `/generate-module`, `/create-angular-feature`, `/review`, `/fix-issue`, `/optimize-query`, `/audit-module`).
  - [`skills/`](.claude/skills/) — 8 AI-invokable playbooks for vertical slices, module boundaries, CQRS, Angular UI generation, SQL optimization, testing, clean architecture, and design patterns.
  - [`agents/`](.claude/agents/) — 5 specialized subagents (backend-architect, angular-expert, sql-optimizer, security-auditor, code-reviewer).
  - [`hooks/`](.claude/hooks/) — PowerShell hook scripts (block-unsafe, format-code, lint-check, run-tests, build-validate). **Opt-in** — not wired into `settings.json` by default.

## Stack assumptions

The rules and skills assume:

- **Backend:** ASP.NET Core 10, C# 13, EF Core 10, SQL Server, MediatR 12, FluentValidation 12, HybridCache (in-memory + Redis), JWT.
- **Frontend:** Angular 21 standalone components, signals, new control flow (`@if`, `@for`), Angular Material, `@ngx-translate`, RTL support.
- **Persistence:** one `DbContext` per module, shared physical SQL Server database (schema-per-module on new tables).
- **Tests:** xUnit + FluentAssertions + NSubstitute.

If your stack differs, edit the rules — they are the contract, not the code.

## How to drop into another project

```bash
# from your project root
git clone https://github.com/agamaldev/claude.git .claude-arch
cp -r .claude-arch/.claude .
cp .claude-arch/CLAUDE.md .
cp .claude-arch/.mcp.json .
cp .claude-arch/ARCHITECTURE_RECOMMENDATIONS.md docs/
rm -rf .claude-arch
```

Then edit `CLAUDE.md` to replace HealixaCare-specific facts (solution name, module list, run commands) with yours, and update `ARCHITECTURE_RECOMMENDATIONS.md` based on your own audit.

## How Claude uses this

1. Opens `CLAUDE.md` — gets project context and the rule index.
2. Loads rules from `.claude/rules/` as needed (cited by skills and agents).
3. Invokes a skill from `.claude/skills/` when a request matches its trigger.
4. Runs a slash command from `.claude/commands/` when you type `/<name>`.
5. Dispatches an agent from `.claude/agents/` for cross-cutting review tasks.
6. Optionally fires hooks from `.claude/hooks/` on tool calls (you opt in by editing `.claude/settings.json`).

## License

MIT — use it, fork it, adapt it. PRs welcome at [github.com/agamaldev/claude](https://github.com/agamaldev/claude).
