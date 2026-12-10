import { Component, EventEmitter, Input, OnChanges, Output, computed, inject, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { ChatService } from '../../../core/services/chat.service';
import { ToastService } from '../../../core/services/toast.service';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';

const MAX_TARGETS = 5;

/**
 * Forward-to picker: recent conversations (the user's already-loaded inbox) with a
 * client-side name filter, multi-select up to 5. The caller owns which message is
 * being forwarded and only renders this when `open` is true.
 */
@Component({
  selector: 'app-forward-picker',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslatePipe, ScrollLockDirective, ImageUrlPipe],
  templateUrl: './forward-picker.component.html',
  styleUrls: ['./forward-picker.component.scss'],
})
export class ForwardPickerComponent implements OnChanges {
  private chat = inject(ChatService);
  private toast = inject(ToastService);

  @Input() open = false;
  @Input() messageId: string | null = null;

  @Output() closed = new EventEmitter<void>();

  query = signal('');
  selected = signal<Set<string>>(new Set());
  sending = signal(false);

  readonly maxTargets = MAX_TARGETS;

  conversations = computed(() => this.chat.conversations());
  filtered = computed(() => {
    const q = this.query().trim().toLowerCase();
    if (!q) return this.conversations();
    return this.conversations().filter((c) => (c.otherUser.displayName ?? '').toLowerCase().includes(q));
  });

  ngOnChanges(): void {
    if (this.open) {
      this.query.set('');
      this.selected.set(new Set());
      this.sending.set(false);
    }
  }

  isSelected(id: string): boolean {
    return this.selected().has(id);
  }

  toggle(id: string): void {
    const next = new Set(this.selected());
    if (next.has(id)) {
      next.delete(id);
    } else {
      if (next.size >= MAX_TARGETS) { this.toast.warning('messages.forwardPicker.maxReached'); return; }
      next.add(id);
    }
    this.selected.set(next);
  }

  initial(name: string | null | undefined): string {
    return (name || '?').charAt(0).toUpperCase();
  }

  requestClose(): void {
    if (this.sending()) return;
    this.closed.emit();
  }

  send(): void {
    const ids = [...this.selected()];
    if (!this.messageId || ids.length === 0 || this.sending()) return;
    this.sending.set(true);
    this.chat.forwardMessage(this.messageId, ids).subscribe({
      next: (res) => {
        this.sending.set(false);
        const sent = res.results.filter((r) => r.status === 'sent').length;
        const failed = res.results.length - sent;
        if (failed === 0) this.toast.success(sent === 1 ? 'messages.forwardPicker.successOne' : 'messages.forwardPicker.successAll', { count: sent });
        else if (sent === 0) this.toast.error('messages.forwardPicker.failedAll');
        else this.toast.warning('messages.forwardPicker.successSome', { sent, failed });
        this.closed.emit();
      },
      error: () => {
        this.sending.set(false);
        this.toast.error('messages.forwardPicker.failedAll');
      },
    });
  }
}
