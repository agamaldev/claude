# Rule — API Conventions

## 1. URL shape

- All endpoints under `/api/<module>/<resource>` (lowercase, plural).
  - `/api/patients`, `/api/patients/{id}`, `/api/patients/{id}/attachments`
  - `/api/auth/login`, `/api/auth/users/{id}`
- IDs in paths are **integers** (surrogate `Id`). Public/opaque references use `Uuid` and live in a separate route segment when needed.
- Versioning via URL or header — `X-Api-Version: 1.0` is the canonical header (configured in `AddAppApiVersioning`).

## 2. Verbs and status codes

| Verb | Use | Success | Failure(s) |
|---|---|---|---|
| `GET /resource` | List (paged) | `200` | `400` invalid query |
| `GET /resource/{id}` | Read one | `200` | `404` |
| `POST /resource` | Create | `200` with id (legacy) or `201` with `Location` (preferred for new endpoints) | `400` `409` |
| `PUT /resource/{id}` | Replace / full update | `200` (or `204`) | `400` `404` `409` |
| `PATCH /resource/{id}` | Partial update | `200` (or `204`) | `400` `404` `409` |
| `DELETE /resource/{id}` | Soft delete | `204` | `404` |

- **Every endpoint declares `Produces<>()`** for success and at least one failure code.
- **`409 Conflict`** for business invariants like "MRN already exists".
- **`422 Unprocessable Entity`** is *not* used today; validation failures map to `400` via `ValidationBehavior`.
- **`401 Unauthorized`** is automatic via JWT middleware.
- **`403 Forbidden`** when authenticated but lacking role/permission.

## 3. Request / response shape

- Requests are `public sealed record` with property names in PascalCase (System.Text.Json default).
- Responses are `public sealed record` ending in `Response`.
- **Pagination response**: `PagedResult<T> { items, totalCount, page, pageSize, totalPages }`.
- **Error response** from `Result<T>.ToHttpResult()`:

```json
{
  "error": {
    "code": "Patient.MrnExists",
    "description": "A patient with that MRN already exists."
  }
}
```

- **Validation error response** from `ValidationBehavior`:

```json
{
  "errors": [
    { "code": "FirstName", "description": "First name is required" },
    { "code": "Email", "description": "Email must be a valid address" }
  ]
}
```

## 4. Auth

- **All endpoints `RequireAuthorization()` by default.** Anonymous endpoints (`AllowAnonymous`) require a comment.
- Role-based auth: `.RequireAuthorization(policy => policy.RequireRole("Admin"))`.
- Policy-based auth for anything non-trivial: register the policy in `AddAuthorization(...)`.
- JWT bearer is the only scheme today. Refresh tokens at `/api/auth/refresh`.

## 5. Headers

- **`X-Correlation-Id`** in every request. Pipeline behavior adds it if missing and echoes it back. Logs propagate it.
- **`X-Tenant-Id`** for multi-tenant scenarios (when introduced). Today, tenant comes from JWT claim.
- **`Authorization: Bearer <jwt>`** for authenticated endpoints.

## 6. Pagination conventions

- Query parameters: `page` (1-based, default 1), `pageSize` (default 20, max 100).
- Filtering: small set of explicit query parameters per endpoint. **No generic OData-style `$filter`.**
- Sorting: `sort=field` and `sortDir=asc|desc`. Allowed fields are whitelisted per endpoint.

## 7. Idempotency

- `POST` is **not** idempotent by default. If a client needs idempotency (payments, etc.), add an `Idempotency-Key` header and a dedicated table to dedupe.
- `PUT` and `DELETE` are idempotent — same call twice must produce the same end state.

## 8. Caching

- Public reads (lookups, configurations) may carry `Cache-Control: public, max-age=...` headers.
- Authenticated personalized reads: `Cache-Control: private` and ETag if you implement them.
- Server-side caching uses `ICacheable` on the query, not HTTP headers.

## 9. CORS

- Dev: `AllowAll` policy (current default).
- Non-dev: explicit allow-list of origins. **Never** ship `*` to production.

## 10. Forbidden by default

- Action verbs in URLs (`/api/patients/create` — use `POST /api/patients`).
- Returning entities directly (always a `Response` DTO).
- Returning `null` body with `200`. Use `204` or wrap in `Result.Failure(NotFound)` and map to `404`.
- Throwing exceptions instead of `Result.Failure(...)` for expected business outcomes.
- Hardcoding role names — register policies.

## 11. Review checklist

- [ ] URL is `/api/<module>/<resource>`, lowercase, plural.
- [ ] HTTP verb matches semantics.
- [ ] `Produces<>()` declared for success + at least one failure.
- [ ] `RequireAuthorization()` unless explicitly anonymous-with-justification.
- [ ] Pagination on list endpoints.
- [ ] Validator covers request shape.
- [ ] Response is a DTO `Response` record.
