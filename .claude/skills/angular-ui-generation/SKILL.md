---
name: angular-ui-generation
description: Use when building or modifying Angular components, pages, forms, lists, or routes in the healixacare-web SPA. Trigger on phrases like "build a UI for X", "create a form for Y", "list the X with pagination", "Angular page for Z".
---

# Angular UI Generation

## Authority

[.claude/rules/angular-standards.md](../../rules/angular-standards.md) governs everything below. Read sections 1–6 before generating.

## Stack and version targeting

- Angular 21 — standalone, signals, new control flow.
- Angular Material 21 — primary component library.
- `@ngx-translate/core` — i18n.
- Reactive Forms, no template-driven forms in new code.

## Component template

```ts
import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ReactiveFormsModule, FormBuilder, Validators } from '@angular/forms';
import { TranslateModule } from '@ngx-translate/core';
import { MatButtonModule } from '@angular/material/button';
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatInputModule } from '@angular/material/input';

@Component({
  selector: 'app-patient-form',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    CommonModule,
    ReactiveFormsModule,
    TranslateModule,
    MatButtonModule,
    MatFormFieldModule,
    MatInputModule,
  ],
  templateUrl: './patient-form.component.html',
  styleUrl: './patient-form.component.scss',
})
export class PatientFormComponent {
  private readonly fb = inject(FormBuilder);

  readonly loading = signal(false);
  readonly form = this.fb.nonNullable.group({
    mrn: ['', [Validators.required, Validators.maxLength(50)]],
    firstName: ['', [Validators.required, Validators.maxLength(100)]],
    lastName: ['', [Validators.required, Validators.maxLength(100)]],
  });
  readonly canSubmit = computed(() => this.form.valid && !this.loading());

  async submit() {
    if (!this.canSubmit()) return;
    this.loading.set(true);
    try {
      // call service
    } finally {
      this.loading.set(false);
    }
  }
}
```

## Template (HTML)

```html
<form [formGroup]="form" (ngSubmit)="submit()">
  <mat-form-field appearance="outline">
    <mat-label>{{ 'patients.form.mrn' | translate }}</mat-label>
    <input matInput formControlName="mrn" />
    @if (form.controls.mrn.hasError('required') && form.controls.mrn.touched) {
      <mat-error>{{ 'common.validation.required' | translate }}</mat-error>
    }
  </mat-form-field>

  @if (loading()) {
    <span>{{ 'common.loading' | translate }}</span>
  }

  <button mat-flat-button color="primary" type="submit" [disabled]="!canSubmit()">
    {{ 'common.save' | translate }}
  </button>
</form>
```

Rules in templates:
- `@if`, `@for`, `@switch` — never `*ngIf`, `*ngFor`.
- `signal()` access is `mySignal()` (call it).
- Every user-visible string is `{{ 'key' | translate }}`.

## List + paged data — pattern

```ts
@Component({...})
export class PatientListComponent {
  private readonly svc = inject(PatientService);

  readonly page = signal(1);
  readonly pageSize = signal(20);
  readonly data = toSignal(
    toObservable(computed(() => ({ page: this.page(), pageSize: this.pageSize() })))
      .pipe(switchMap(p => this.svc.list(p.page, p.pageSize))),
    { initialValue: { items: [], totalCount: 0 } }
  );

  next() { this.page.update(p => p + 1); }
  prev() { this.page.update(p => Math.max(1, p - 1)); }
}
```

## Service template

```ts
import { Injectable, inject } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable } from 'rxjs';
import { environment } from '../../../environments/environment';
import { Patient, PagedResult } from '../models/patient.model';

@Injectable({ providedIn: 'root' })
export class PatientService {
  private readonly http = inject(HttpClient);
  private readonly base = `${environment.apiBaseUrl}/api/patients`;

  list(page: number, pageSize: number): Observable<PagedResult<Patient>> {
    return this.http.get<PagedResult<Patient>>(this.base, { params: { page, pageSize } });
  }

  getById(id: number): Observable<Patient> {
    return this.http.get<Patient>(`${this.base}/${id}`);
  }

  create(dto: Omit<Patient, 'patientId'>): Observable<number> {
    return this.http.post<number>(this.base, dto);
  }

  update(id: number, dto: Patient): Observable<void> {
    return this.http.put<void>(`${this.base}/${id}`, dto);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.base}/${id}`);
  }
}
```

## Routes template

```ts
import { Routes } from '@angular/router';
import { authGuard } from '../../core/guards/auth.guard';

export const PATIENTS_ROUTES: Routes = [
  {
    path: '',
    canActivate: [authGuard],
    children: [
      {
        path: '',
        loadComponent: () => import('./components/patient-list/patient-list.component')
          .then(m => m.PatientListComponent),
      },
      {
        path: 'new',
        loadComponent: () => import('./components/patient-form/patient-form.component')
          .then(m => m.PatientFormComponent),
      },
      {
        path: ':id',
        loadComponent: () => import('./components/patient-detail/patient-detail.component')
          .then(m => m.PatientDetailComponent),
      },
      {
        path: ':id/edit',
        loadComponent: () => import('./components/patient-form/patient-form.component')
          .then(m => m.PatientFormComponent),
      },
    ],
  },
];
```

## RTL support

The app supports Arabic (RTL). For each new screen:

1. Render in LTR (English) and confirm.
2. Switch language to Arabic. Verify:
   - Text reads right-to-left.
   - Icons that imply direction (arrows, chevrons) are mirrored.
   - Lists, table columns, form fields preserve correct order.
3. Use `dir="rtl"` at the layout level — never per-component CSS hacks.

## i18n keys

Add to BOTH `assets/i18n/en.json` and `assets/i18n/ar.json` in the same PR.

Namespacing: `<feature>.<area>.<element>`.

```json
{
  "patients": {
    "title": "Patients",
    "form": {
      "mrn": "MRN",
      "firstName": "First name"
    },
    "list": {
      "empty": "No patients yet"
    }
  }
}
```

## Common mistakes

- Using `*ngIf` / `*ngFor` in a new file — switch to `@if` / `@for`.
- Forgetting `OnPush`.
- Forgetting to call signals (`this.data` instead of `this.data()`).
- Hardcoding strings — every visible string is i18n.
- Subscribing manually without `takeUntilDestroyed()` — leak.
- Putting business logic in components — push it into services.
- Reaching for NgRx — start with signals + service; introduce a store only when state crosses many components.
