# Rule — Angular Standards (Angular 21)

> Angular 21 is signals-first, standalone-first, control-flow-first. New code uses the new way. Existing legacy code is migrated opportunistically, not in one big bang.

## 1. Components

- **Standalone only.** No `NgModule`s in new code. The app uses `bootstrapApplication`.
- **OnPush change detection by default.** `changeDetection: ChangeDetectionStrategy.OnPush`.
- **Signals for state.** `signal()`, `computed()`, `effect()`. Avoid manual subscriptions in components — use `toSignal()`.
- **`inject()` over constructor injection.** Reserve constructor only for `super()` calls.
- **New control flow.** `@if`, `@for`, `@switch`. **Do not** use `*ngIf`, `*ngFor`, `*ngSwitch` in new code.
- **`input()` / `output()` functions** instead of `@Input()` / `@Output()` decorators.
- **`viewChild()` / `contentChild()`** signal-based queries instead of `@ViewChild`.

## 2. File layout per feature

```
src/app/features/<feature>/
├── components/
│   ├── <name>-list/<name>-list.component.ts
│   ├── <name>-form/<name>-form.component.ts
│   └── <name>-detail/<name>-detail.component.ts
├── services/
│   └── <feature>.service.ts
├── models/
│   └── <name>.model.ts
└── <feature>.routes.ts
```

- One component = one folder when the component has its own `.html` / `.scss`. Single-file inline components for trivial UI only.
- Component selector: `app-<feature>-<name>`.

## 3. Routing

- Each feature exposes a `<feature>.routes.ts` exporting a `Routes` array.
- The root `app.routes.ts` lazy-loads features:

```ts
{
  path: 'patients',
  loadChildren: () => import('./features/patients/patients.routes').then(m => m.PATIENTS_ROUTES),
  canActivate: [authGuard],
}
```

- **Route-level guards** (not component-level).
- **`canMatch` for authorization-by-role**, `canActivate` for session presence.
- **`@defer` blocks** for heavy below-the-fold UI.

## 4. Services and HTTP

- Services are `providedIn: 'root'` unless feature-scoped (provided in route).
- HTTP calls return `Observable<T>` from services; components convert to signals at the consumption site via `toSignal()`.
- One service per resource: `PatientService`, not `PatientsApiService` + `PatientsStateService` unless state genuinely needs separating.
- **Error handling lives in an HTTP interceptor**, not in every component.
- API base URL comes from `environment.apiBaseUrl`. Never hardcode.

## 5. Forms

- **Reactive Forms** for anything beyond single-input. `FormGroup` + `FormControl` + typed forms.
- Validation messages from i18n keys (`@ngx-translate`), not hardcoded.
- Submit buttons disabled until `form.valid` AND `!loading`.

## 6. State management

- Default: signals + services.
- If a feature has multi-page workflows or cross-component shared state, introduce a small `<Feature>StoreService` with signals. Don't reach for NgRx/SignalStore until the complexity demands it.

## 7. i18n

- Every user-visible string comes from `src/assets/i18n/{en,ar}.json`.
- The app supports **RTL** (Arabic). Always test layouts in both LTR and RTL.
- Use `transloco`/`ngx-translate` pipes in templates: `{{ 'patients.title' | translate }}`.
- Translation keys are dot-namespaced: `<feature>.<context>.<element>`.

## 8. Styling

- Component styles are scoped via standalone defaults; **no `:host ::ng-deep`** unless touching Material internals.
- Global styles in `src/styles.scss`; theme tokens live there.
- Tailwind is **not** in use — stick to Angular Material + component SCSS.
- Use `clamp()`, CSS variables, and Material's CDK breakpoints for responsive behavior.

## 9. Testing

- Vitest is the runner. Tests live next to the unit under test: `foo.component.spec.ts`.
- Component tests: shallow render, assert on rendered output and emitted outputs.
- Service tests: mock `HttpClient` via `HttpTestingController`.
- Test names: `describe('<unit>', () => { it('<what it does>', ...) })`. No "should …" prefix.

## 10. Build and quality gates

- `npm run build` must succeed with zero TS errors and zero Angular build warnings.
- `npm run test` must pass.
- `npx ng lint` if a linter is configured.
- Bundle budgets in `angular.json` are enforced; if a feature exceeds, lazy-load it.

## 11. Forbidden by default

- `*ngIf`, `*ngFor`, `*ngSwitch` (new code).
- `@Input()` / `@Output()` decorators (new code; use `input()`/`output()`).
- Manual `subscribe()` in components without `takeUntilDestroyed()`.
- `any` in production code. `unknown` + narrowing instead.
- Logic in templates beyond pipes and signal reads.
- `console.log` left in committed code.
