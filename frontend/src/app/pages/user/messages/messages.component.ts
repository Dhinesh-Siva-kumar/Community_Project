import { Component, inject, signal } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { ChatPanelComponent } from '../../../shared/components/chat-panel/chat-panel.component';

/** Standalone Messages inbox (`/user/messages[/:conversationId]`). */
@Component({
  selector: 'app-messages',
  standalone: true,
  imports: [TranslatePipe, ChatPanelComponent],
  templateUrl: './messages.component.html',
  styleUrls: ['./messages.component.scss'],
})
export class MessagesComponent {
  private route = inject(ActivatedRoute);

  /** Follows the URL so a push tap / header link / profile Message button can switch conversations in place. */
  conversationId = signal<string | null>(this.route.snapshot.paramMap.get('conversationId'));

  constructor() {
    this.route.paramMap.subscribe((p) => this.conversationId.set(p.get('conversationId')));
  }
}
