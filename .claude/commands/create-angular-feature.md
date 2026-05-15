---
description: Scaffold a new Angular feature folder with list + form + detail components, a service, models, and lazy routes.
argument-hint: <feature-name> [resource-name]
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(npx ng build:*)
---

# /create-angular-feature

Create a new feature in the Angular SPA following [.claude/rules/angular-standards.md](../rules/angular-standards.md).

## Inputs

`$ARGUMENTS` — `<feature-name>` (kebab-case, e.g., `pharmacy`). Optional `<resource-name>` (kebab-case singular, e.g., `medicine`). Defaults to feature name.

## Steps

1. **Confirm the location**: `src/Frontend/healixacare-web/src/app/features/<feature-name>/` must not exist yet.
2. **Create folders**:
   ```
   features/<feature-name>/
   ├── components/
   │   ├── <resource>-list/
   │   ├── <resource>-form/
   │   └── <resource>-detail/
   ├── models/
   │   └── <resource>.model.ts
   ├── services/
   │   └── <feature-name>.service.ts
   └── <feature-name>.routes.ts
   ```
3. **Model** — TypeScript interface mirroring the backend `Response` record, with `Id`, `Uuid` if exposed, audit fields.
4. **Service** — `@Injectable({ providedIn: 'root' })`, `inject(HttpClient)`. Methods: `list(page, pageSize)`, `getById(id)`, `create(dto)`, `update(id, dto)`, `delete(id)`. Base URL from `environment.apiBaseUrl + '/api/<feature-name>/<resource>'`.
5. **Components** — standalone, `OnPush`, signals for state, new control flow (`@if`, `@for`).
   - **List**: paginated table, search, sort, action buttons.
   - **Form**: reactive form, validation, submit disabled until valid.
   - **Detail**: read view with edit/delete actions.
6. **Routes** — `<feature-name>.routes.ts` exports `<FEATURE>_ROUTES: Routes`. Add child routes for `/`, `/new`, `/:id`, `/:id/edit`. Use `canMatch` guards for role-based access.
7. **Wire into root** — edit `src/app/app.routes.ts` to lazy-load: `{ path: '<feature-name>', loadChildren: () => import('./features/<feature-name>/<feature-name>.routes').then(m => m.<FEATURE>_ROUTES), canActivate: [authGuard] }`.
8. **Add nav entry** — update the main layout component to include this feature.
9. **i18n keys** — add a `<feature-name>` block to both `assets/i18n/en.json` and `assets/i18n/ar.json`.
10. **Build**: `cd src/Frontend/healixacare-web && npx ng build`. Fix any TS errors.

## Outputs

- New feature folder that builds.
- Lazy route wired into app.routes.ts.
- Translation keys in `en.json` and `ar.json`.

## Don't

- Don't use `*ngIf`, `*ngFor`, `*ngSwitch` — use `@if`, `@for`, `@switch`.
- Don't use `@Input()` / `@Output()` decorators — use `input()` / `output()` functions.
- Don't hardcode user-visible strings — every string is a translation key.
- Don't bypass the auth guard.
- Don't create an NgModule.
