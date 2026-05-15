# Rule — Security

## 1. Secrets

- **Never** commit secrets. The repo `appsettings.json` ships placeholder values; real values come from environment variables, user-secrets (`dotnet user-secrets`), or a secret manager (Azure Key Vault, AWS Secrets Manager).
- **Never** log secrets, JWTs, refresh tokens, passwords, or PII (names, MRNs, NIDs, phones, emails).
- `.gitignore` already excludes `secrets.json`, `.env`, `*.pfx`. `.claude/settings.json` blocks Reads against those.
- The default `JwtSettings.Secret` in `appsettings.json` is for local dev only. It must be replaced before any deploy.

## 2. AuthN / AuthZ

- **JWT bearer is the only scheme.** HMAC-SHA256 signing, issuer + audience validated, lifetime validated, clock skew = 0.
- **`RequireAuthorization()` is the default** on every endpoint. Anonymous endpoints carry a comment explaining why.
- **Refresh tokens** are persisted and revoked-on-use. On password change / suspicious activity, revoke all refresh tokens for the user.
- **Passwords**: hashed with BCrypt. Never compared with `==`. Never stored, logged, or returned.
- **Multi-tenant isolation**: tenant comes from the JWT claim, not from a request header that the client controls. `TenantId` flows through `ICurrentUserService` into global query filters.

## 3. Input validation

- Every command/query has a FluentValidation validator. The `ValidationBehavior` runs before the handler.
- **No raw SQL string interpolation.** Use `FromSqlInterpolated` (it parameterizes) when raw SQL is unavoidable.
- **File uploads**: validate size, MIME type, extension; rename to a UUID on disk; never echo back user-provided file names without sanitization.
- **Email / phone / URL** validated with FluentValidation built-ins, not handrolled regex.

## 4. Data protection

- **PII** (patient names, MRNs, NIDs, phones, addresses, diagnoses) is sensitive. Log only IDs, never PII bodies.
- **Audit trail**: `CreatedBy`, `ModifiedBy`, `DeletedBy` are populated automatically from `ICurrentUserService`. Don't bypass.
- **Soft delete** preserves the row; only hard-delete via a documented retention policy.
- **At-rest encryption**: SQL Server TDE in non-dev environments.
- **In-transit encryption**: HTTPS everywhere. `RequireHttpsMetadata` is `false` only in dev.

## 5. OWASP top-10 mapping

| Risk | Where we address it |
|---|---|
| Injection | EF Core parameterization, no raw SQL concat, FluentValidation |
| Broken auth | JWT + refresh rotation + BCrypt, `RequireAuthorization()` default |
| Sensitive data exposure | No PII in logs, HTTPS, secrets out of code |
| XML external entities | Not applicable (JSON only) |
| Broken access control | Policies + `[Authorize(Policy=...)]` per endpoint; tenant filter |
| Security misconfig | No default JWT secret in prod; `AllowAll` CORS is dev-only |
| XSS | API only — frontend uses Angular's built-in sanitization. Don't `bypassSecurityTrustHtml` user input |
| Insecure deserialization | `System.Text.Json` defaults; no `TypeNameHandling.All` |
| Vulnerable components | Renovate / Dependabot; `dotnet list package --vulnerable` |
| Insufficient logging | Pipeline `LoggingBehavior` + `X-Correlation-Id` in every request |

## 6. Frontend specifics

- **No tokens in localStorage** unless XSS hardening is acceptable. Prefer httpOnly cookies for refresh tokens; access tokens may live in memory.
- **Sanitize**: Angular auto-sanitizes interpolation. **Never** `[innerHTML]` user content without `DomSanitizer` review.
- **CSP**: ship a strict CSP for the SPA; no `unsafe-inline` outside dev.
- **Route guards**: `canMatch` for role-based access, not template-only `*ngIf`.

## 7. Dependency hygiene

- `dotnet list package --vulnerable --include-transitive` runs in CI.
- `npm audit` runs in CI; critical → fail.
- Pin major versions; allow minor drift via Renovate PRs.

## 8. Forbidden by default

- Logging full request/response bodies in handlers.
- Bypassing the auth pipeline for "internal" endpoints — internal endpoints exist behind network ACLs, not behind `AllowAnonymous`.
- Storing PII in shared caches without explicit expiry policy.
- Returning the same generic 401 vs 403 — distinguish "not authenticated" from "not authorized".
- Trusting client-supplied tenant IDs.
- Echoing exception messages to the client in non-dev (`ExceptionHandlingBehavior` already redacts).

## 9. Review checklist

- [ ] No secrets in code or configs.
- [ ] `RequireAuthorization()` set, or `AllowAnonymous` justified.
- [ ] Validator present for every command/query.
- [ ] No PII in logs or error bodies.
- [ ] Tenant comes from claims, not from request.
- [ ] Audit fields populated via `ICurrentUserService`.
- [ ] CORS is dev-only `*`; production uses allow-list.
