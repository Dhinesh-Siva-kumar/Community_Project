import { isSuperAdmin } from '../../../../../shared/utils/roles';
import { Component, Output, EventEmitter, inject, signal, OnInit, computed } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ReactiveFormsModule, FormBuilder, FormGroup, Validators, AbstractControl, ValidationErrors } from '@angular/forms';
import { debounceTime, distinctUntilChanged, switchMap, of } from 'rxjs';
import { UserService, AdminCreateUserPayload } from '../../../../../core/services/user.service';
import { AuthService } from '../../../../../core/services/auth.service';
import { ToastService } from '../../../../../core/services/toast.service';
import { SearchableSelectComponent, SelectOption } from '../../../../../shared/components/searchable-select/searchable-select.component';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../../../../shared/directives/scroll-lock.directive';

/** Upper, lower, digit and special character (Tamil letters count for both cases). */
function strongPasswordValidator(c: AbstractControl): ValidationErrors | null {
  const v: string = c.value || '';
  if (!v) return null;
  const ok = /[A-Z஀-௿]/.test(v) && /[a-z஀-௿]/.test(v) && /[0-9]/.test(v) && /[^A-Za-z0-9஀-௿]/.test(v);
  return ok ? null : { weakPassword: true };
}

/** Mirrors AdminCreateUserDto: ADMIN needs an email, anyone needs email or phone. */
function contactRequired(g: AbstractControl): ValidationErrors | null {
  const email = (g.get('email')?.value || '').trim();
  const phone = (g.get('phoneNo')?.value || '').trim();
  if (g.get('role')?.value === 'ADMIN' && !email) return { adminEmailRequired: true };
  if (!email && !phone) return { contactRequired: true };
  return null;
}

@Component({
  selector: 'app-add-user-drawer',
  standalone: true,
  imports: [CommonModule, ReactiveFormsModule, SearchableSelectComponent, TranslatePipe, ScrollLockDirective],
  templateUrl: './add-user-drawer.component.html',
  styleUrls: ['./add-user-drawer.component.scss'],
})
export class AddUserDrawerComponent implements OnInit {
  @Output() close       = new EventEmitter<void>();
  @Output() userCreated = new EventEmitter<void>();

  private fb          = inject(FormBuilder);
  private userService = inject(UserService);
  private authService = inject(AuthService);
  private toast       = inject(ToastService);
  private translate   = inject(TranslateService);

  form!: FormGroup;
  submitting    = signal(false);
  usernameState = signal<'idle' | 'checking' | 'available' | 'taken'>('idle');
  showPassword  = signal(false);
  showConfirm   = signal(false);

  toggleShowPassword(): void { this.showPassword.update((v) => !v); }
  toggleShowConfirm():  void { this.showConfirm.update((v) => !v); }

  countries       = signal<{ id: number; name: string }[]>([]);
  countryOptions  = computed<SelectOption[]>(() =>
    this.countries().map((c) => ({ value: c.id, label: c.name }))
  );

  roleOptions = computed<SelectOption[]>(() => [
    { value: 'USER', label: this.translate.instant('admin.addUser.roleUser') },
    { value: 'ADMIN', label: this.translate.instant('admin.addUser.roleAdmin') },
  ]);

  // Only a super admin may grant the ADMIN role when creating a user —
  // mirrors the backend check in users.service.ts::adminCreateUser.
  isSuperAdmin = computed(() => isSuperAdmin(this.authService.currentUser()?.role));

  ngOnInit(): void {
    this.form = this.fb.group({
      displayName: ['', [Validators.required, Validators.minLength(2)]],
      // Same rule as the backend (common/user-lookup.ts usernameSchema).
      userName:    ['', [Validators.required, Validators.minLength(3), Validators.maxLength(20), Validators.pattern(/^[a-zA-Z0-9_஀-௿]+$/)]],
      email:       ['', [Validators.email]],
      phoneNo:     ['', [Validators.minLength(6), Validators.maxLength(20)]],
      // Same policy as registration (backend common/password.ts).
      password:    ['', [Validators.required, Validators.minLength(8), Validators.maxLength(64), strongPasswordValidator]],
      confirmPassword: ['', Validators.required],
      countryId:   [null],
      role:        ['USER'],
    }, { validators: [this.passwordsMatch, contactRequired] });

    // Debounced username check
    this.form.get('userName')!.valueChanges.pipe(
      debounceTime(400),
      distinctUntilChanged(),
      switchMap((val: string) => {
        if (!val || val.length < 3) { this.usernameState.set('idle'); return of(null); }
        this.usernameState.set('checking');
        return this.authService.checkUsername(val);
      }),
    ).subscribe((res: any) => {
      if (res === null) return;
      // The API answers { exists }; usernames are case-insensitive server-side.
      this.usernameState.set(res?.exists ? 'taken' : 'available');
      if (res?.exists === true) {
        this.form.get('userName')!.setErrors({ taken: true });
      }
    });

    this.authService.getCountries().subscribe({
      next: (data: any) => this.countries.set(data?.data || []),
      error: () => {},
    });
  }

  /** Admin accounts need an email; member accounts need an email or a phone. */
  emailRequired(): boolean {
    return this.form.get('role')?.value === 'ADMIN';
  }

  private passwordsMatch(g: AbstractControl) {
    const p = g.get('password')?.value;
    const c = g.get('confirmPassword')?.value;
    return p && c && p !== c ? { mismatch: true } : null;
  }

  passwordStrength(): { label: string; level: number; color: string } {
    const p = this.form.get('password')?.value || '';
    let score = 0;
    if (p.length >= 8)             score++;
    if (/[A-Z]/.test(p))           score++;
    if (/[0-9]/.test(p))           score++;
    if (/[^A-Za-z0-9]/.test(p))   score++;
    const map = [
      { label: 'admin.addUser.label.tooShort', level: 0, color: '#e5e7eb' },
      { label: 'admin.addUser.label.weak',      level: 1, color: '#ef4444' },
      { label: 'admin.addUser.label.fair',      level: 2, color: '#f59e0b' },
      { label: 'admin.addUser.label.good',      level: 3, color: '#3b82f6' },
      { label: 'admin.addUser.label.strong',    level: 4, color: '#22c55e' },
    ];
    return p.length < 8 ? map[0] : map[score];
  }

  submit(): void {
    if (this.form.invalid || this.usernameState() === 'taken') return;
    this.submitting.set(true);

    const v = this.form.getRawValue();
    const payload: AdminCreateUserPayload = {
      userName:    v.userName,
      displayName: v.displayName,
      password:    v.password,
      email:       v.email || undefined,
      phoneNo:     v.phoneNo || undefined,
      countryId:   v.countryId || undefined,
      role:        this.isSuperAdmin() ? v.role : undefined,
    };

    this.userService.adminCreateUser(payload).subscribe({
      next: () => {
        this.submitting.set(false);
        this.userCreated.emit();
      },
      error: (err) => {
        this.toast.errorFrom(err, 'Failed to create user');
        this.submitting.set(false);
      },
    });
  }

  hasError(field: string, error: string): boolean {
    const ctrl = this.form.get(field);
    return !!(ctrl?.touched && ctrl?.hasError(error));
  }
}
