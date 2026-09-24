import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  ViewChild,
  forwardRef,
  input,
  signal,
} from '@angular/core';
import { ControlValueAccessor, FormsModule, NG_VALUE_ACCESSOR } from '@angular/forms';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';

@Component({
  selector: 'app-tag-input',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslatePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [
    {
      provide: NG_VALUE_ACCESSOR,
      useExisting: forwardRef(() => TagInputComponent),
      multi: true,
    },
  ],
  template: `
    @if (multiline()) {
      <!-- Multi-line mode (e.g. community rules): each item may span several
           lines; pasted line breaks are kept. Enter adds, Shift+Enter = new line. -->
      <div class="tag-ml" [class.tag-ml--disabled]="isDisabled()">
        @if (tags().length > 0) {
          <ol class="tag-ml__list">
            @for (tag of tags(); track $index) {
              <li class="tag-ml__item">
                <span class="tag-ml__num" aria-hidden="true">{{ $index + 1 }}</span>
                <span class="tag-ml__text">{{ tag }}</span>
                <button type="button" class="tag-ml__remove"
                  [attr.aria-label]="'components.tagInput.remove' | translate:{ tag: tag }"
                  (click)="removeTag(tag, $event)">
                  <i class="bi bi-x-lg"></i>
                </button>
              </li>
            }
          </ol>
        }
        <div class="tag-input-host tag-input-host--ml" [class.tag-input-host--focus]="focused" [class.tag-input-host--disabled]="isDisabled()"
          (click)="focusInput()">
          <textarea
            #inputEl
            class="tag-input-host__field tag-input-host__field--ml"
            rows="2"
            [(ngModel)]="inputValue"
            [disabled]="isDisabled()"
            [attr.maxlength]="maxLength()"
            [placeholder]="placeholder()"
            [attr.spellcheck]="spellcheck()"
            (input)="autoGrow()"
            (keydown)="onKeydown($event)"
            (focus)="focused = true"
            (blur)="onBlur()"
          ></textarea>
        </div>
        <div class="tag-ml__meta">
          <span class="tag-ml__hint"><i class="bi bi-keyboard"></i> {{ 'components.tagInput.multilineHint' | translate }}</span>
          @if (maxLength() && inputValue.length) {
            <span class="tag-ml__count" [class.tag-ml__count--near]="inputValue.length >= maxLength()! * 0.9">{{ inputValue.length }}/{{ maxLength() }}</span>
          }
        </div>
        @if (tags().length > 0) {
          <div class="tag-input-hint">
            {{ tags().length }} {{ itemLabel() }}{{ tags().length === 1 ? '' : 's' }} added
            &nbsp;·&nbsp;
            <button type="button" class="tag-input-clear-all" (click)="clearAll()">Clear all</button>
          </div>
        }
      </div>
    } @else {
    <div
      class="tag-input-host"
      [class.tag-input-host--focus]="focused"
      [class.tag-input-host--disabled]="isDisabled()"
      (click)="focusInput()"
    >
      <!-- Rendered tag chips -->
      @for (tag of tags(); track tag) {
        <span class="tag-chip">
          <span class="tag-chip__label">{{ tag }}</span>
          <button
            type="button"
            class="tag-chip__remove"
            [attr.aria-label]="'components.tagInput.remove' | translate:{ tag: tag }"
            (click)="removeTag(tag, $event)"
          >
            <i class="bi bi-x"></i>
          </button>
        </span>
      }

      <!-- Free-text input -->
      <input
        #inputEl
        type="text"
        class="tag-input-host__field"
        [(ngModel)]="inputValue"
        [disabled]="isDisabled()"
        [attr.maxlength]="maxLength()"
        [placeholder]="tags().length === 0 ? placeholder() : ''"
        autocomplete="off"
        autocorrect="off"
        [attr.spellcheck]="spellcheck()"
        (keydown)="onKeydown($event)"
        (focus)="focused = true"
        (blur)="onBlur()"
      />
    </div>

    @if (tags().length > 0) {
      <div class="tag-input-hint">
        {{ tags().length }} {{ itemLabel() }}{{ tags().length === 1 ? '' : 's' }} added
        &nbsp;·&nbsp;
        <button type="button" class="tag-input-clear-all" (click)="clearAll()">
          Clear all
        </button>
      </div>
    }
    }
  `,
  styles: [`
    .tag-input-host {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 6px;
      min-height: 42px;
      padding: 6px 10px;
      border: 1.5px solid var(--th-dropdown-border, #E7E5E4);
      border-radius: 12px;
      background: var(--th-dropdown-bg, #fff);
      cursor: text;
      transition: border-color 150ms ease, box-shadow 150ms ease;

      &--focus {
        border-color: var(--th-primary, #FBBF24);
        box-shadow: 0 0 0 3px rgba(251, 191, 36, 0.18);
      }

      &--disabled {
        background: var(--color-bg-hover-light, #F5F5F4);
        cursor: not-allowed;
        opacity: 0.65;
      }

      &__field {
        flex: 1;
        min-width: 120px;
        border: none;
        outline: none;
        background: transparent;
        font-size: 0.875rem;
        color: var(--color-text-primary, #292524);
        padding: 2px 0;

        &::placeholder { color: var(--th-placeholder-color, #A8A29E); }
        &:disabled { cursor: not-allowed; }
      }
    }

    .tag-chip {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 3px 8px 3px 10px;
      background: var(--th-chip-bg, #FEF3C7);
      border: 1px solid var(--th-chip-border, #FDE68A);
      border-radius: 9999px;
      font-size: 0.8125rem;
      font-weight: 500;
      color: var(--th-chip-color, #92400E);
      white-space: nowrap;
      animation: tagIn 150ms ease;

      &__label { line-height: 1.4; }

      &__remove {
        display: flex;
        align-items: center;
        justify-content: center;
        width: 16px;
        height: 16px;
        border: none;
        background: rgba(146, 64, 14, 0.15);
        border-radius: 50%;
        color: var(--th-chip-color, #92400E);
        font-size: 0.65rem;
        cursor: pointer;
        padding: 0;
        transition: background 100ms ease;

        &:hover { background: rgba(146, 64, 14, 0.3); }
      }
    }

    .tag-input-host--ml { padding: 8px 10px; }
    .tag-input-host__field--ml {
      width: 100%;
      min-height: 44px;
      max-height: 220px;
      resize: none;
      line-height: 1.5;
      font-family: inherit;
      overflow-y: auto;
    }

    .tag-ml { display: flex; flex-direction: column; gap: 8px; }
    .tag-ml__list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px; }
    .tag-ml__item {
      display: flex;
      align-items: flex-start;
      gap: 10px;
      padding: 8px 8px 8px 10px;
      border: 1px solid var(--th-chip-border, #FDE68A);
      border-radius: 10px;
      background: var(--th-chip-bg, #FEF3C7);
      animation: tagIn 150ms ease;
    }
    .tag-ml__num {
      flex-shrink: 0;
      min-width: 20px;
      height: 20px;
      border-radius: 50%;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      background: var(--th-chip-color, #92400E);
      color: var(--th-dropdown-bg, #fff);
      font-size: 0.7rem;
      font-weight: 700;
      margin-top: 1px;
    }
    .tag-ml__text {
      flex: 1;
      min-width: 0;
      font-size: 0.875rem;
      line-height: 1.5;
      color: var(--color-text-primary, #292524);
      white-space: pre-line;
      overflow-wrap: anywhere;
    }
    .tag-ml__remove {
      flex-shrink: 0;
      width: 26px;
      height: 26px;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      border: none;
      border-radius: 6px;
      background: transparent;
      color: var(--th-chip-color, #92400E);
      font-size: 0.7rem;
      cursor: pointer;
      &:hover { background: rgba(146, 64, 14, 0.15); }
      &:focus-visible { outline: 2px solid var(--th-primary, #FBBF24); outline-offset: 1px; }
    }
    .tag-ml__meta { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
    .tag-ml__hint { display: inline-flex; align-items: center; gap: 5px; font-size: 0.72rem; color: var(--th-placeholder-color, #A8A29E); }
    .tag-ml__count { font-size: 0.72rem; color: var(--th-placeholder-color, #A8A29E); font-variant-numeric: tabular-nums; }
    .tag-ml__count--near { color: var(--color-danger, #DC2626); font-weight: 600; }

    .tag-input-hint {
      margin-top: 4px;
      font-size: 0.75rem;
      color: var(--th-placeholder-color, #A8A29E);
    }

    .tag-input-clear-all {
      border: none;
      background: none;
      padding: 0;
      font-size: 0.75rem;
      color: var(--color-danger, #DC2626);
      cursor: pointer;
      text-decoration: underline;
      text-underline-offset: 2px;
    }

    @keyframes tagIn {
      from { opacity: 0; transform: scale(0.8); }
      to   { opacity: 1; transform: scale(1); }
    }
  `],
})
export class TagInputComponent implements ControlValueAccessor {

  // ── Inputs ────────────────────────────────────────────────────
  readonly placeholder = input<string>('components.tagInput.placeholder');
  readonly maxLength = input<number | null>(null);
  readonly itemLabel = input<string>('skill');
  readonly commitOnComma = input<boolean>(true);
  /** Off by default — short keyword-style tags (e.g. job skills) don't benefit from it. Free-text tag fields (e.g. community rules) opt in. */
  readonly spellcheck = input<boolean>(false);
  /** Multi-line items (a textarea): pasted line breaks are kept, Enter adds the
   * item, Shift+Enter inserts a new line, and items render as a numbered list. */
  readonly multiline = input<boolean>(false);

  @ViewChild('inputEl') inputElRef!: ElementRef<HTMLInputElement | HTMLTextAreaElement>;

  // ── State ─────────────────────────────────────────────────────
  protected tags        = signal<string[]>([]);
  protected isDisabled  = signal(false);
  protected inputValue  = '';
  protected focused     = false;

  // ── ControlValueAccessor ──────────────────────────────────────
  private _onChange: (v: string[]) => void = () => {};
  private _onTouched: () => void = () => {};

  writeValue(v: string[] | null): void {
    this.tags.set(Array.isArray(v) ? [...v] : []);
  }

  registerOnChange(fn: (v: string[]) => void): void { this._onChange = fn; }
  registerOnTouched(fn: () => void): void          { this._onTouched = fn; }
  setDisabledState(disabled: boolean): void         { this.isDisabled.set(disabled); }

  // ── Interaction ───────────────────────────────────────────────
  protected focusInput(): void {
    if (!this.isDisabled()) this.inputElRef?.nativeElement.focus();
  }

  protected onKeydown(e: KeyboardEvent): void {
    if (e.key === 'Enter' && this.multiline() && e.shiftKey) {
      return; // newline inside the current item
    }
    if (e.key === 'Enter' || (e.key === ',' && this.commitOnComma())) {
      e.preventDefault();
      this.commitTag();
    } else if (e.key === 'Backspace' && this.inputValue === '') {
      this.removeLastTag();
    }
  }

  protected onBlur(): void {
    this.focused = false;
    // Commit any pending text on blur
    this.commitTag();
    this._onTouched();
  }

  protected removeTag(tag: string, e: MouseEvent): void {
    e.stopPropagation();
    const next = this.tags().filter(t => t !== tag);
    this.tags.set(next);
    this._onChange(next);
    this._onTouched();
  }

  protected clearAll(): void {
    this.tags.set([]);
    this.inputValue = '';
    this._onChange([]);
    this._onTouched();
  }

  /** Textarea grows with its content (up to its CSS max-height). */
  protected autoGrow(): void {
    const el = this.inputElRef?.nativeElement;
    if (!el || !this.multiline()) return;
    el.style.height = 'auto';
    el.style.height = `${el.scrollHeight}px`;
  }

  /** Normalises line endings, trims trailing spaces per line and collapses runs of blank lines. */
  private normaliseMultiline(text: string): string {
    return text
      .replace(/\r\n?/g, '\n')
      .split('\n')
      .map((line) => line.replace(/\s+$/, ''))
      .join('\n')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  private commitTag(): void {
    const raw = this.multiline()
      ? this.normaliseMultiline(this.inputValue)
      : this.inputValue.trim().replace(/,+$/, '').trim();
    if (!raw) return;

    const existing = this.tags();
    // Deduplicate (case-insensitive)
    if (existing.some(t => t.toLowerCase() === raw.toLowerCase())) {
      this.inputValue = '';
      return;
    }

    const next = [...existing, raw];
    this.tags.set(next);
    this._onChange(next);
    this.inputValue = '';
    // Shrink the textarea back once its text has been added.
    if (this.multiline()) setTimeout(() => this.autoGrow());
  }

  private removeLastTag(): void {
    const current = this.tags();
    if (!current.length) return;
    const next = current.slice(0, -1);
    this.tags.set(next);
    this._onChange(next);
  }
}
