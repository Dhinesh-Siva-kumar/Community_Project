import { TestBed } from '@angular/core/testing';
import { Subject, of } from 'rxjs';
import { signal } from '@angular/core';

import { ChatService } from './chat.service';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import { ChatConversation, ChatMessage } from '../models';

function conv(id: string, lastMessageAt: string | null, unreadCount = 0): ChatConversation {
  return {
    id, contextType: 'direct', lastMessagePreview: 'hi', lastMessageAt, unreadCount,
    otherUser: { id: `u-${id}`, displayName: id, avatar: null, online: false, lastActiveAt: null },
  } as ChatConversation;
}

function msg(id: string, conversationId: string, senderId: string): ChatMessage {
  return { id, conversationId, senderId, text: 'hello', createdAt: '2026-01-02T00:00:00.000Z', deliveredAt: null, readAt: null };
}

describe('ChatService', () => {
  let api: jasmine.SpyObj<ApiService>;
  let service: ChatService;

  beforeEach(() => {
    api = jasmine.createSpyObj<ApiService>('ApiService', ['get', 'post', 'put', 'patch', 'delete', 'postWithFile']);
    TestBed.configureTestingModule({
      providers: [
        { provide: ApiService, useValue: api },
        {
          provide: AuthService,
          // No user is ever emitted, so no socket is opened: every send takes the REST path.
          useValue: { authStateChanges$: new Subject(), currentUser: signal({ id: 'me' }), getAccessToken: () => 't' },
        },
      ],
    });
    service = TestBed.inject(ChatService);
  });

  it('sends over REST with a clientId and moves the conversation to the top of the inbox', async () => {
    service.conversations.set([conv('a', '2026-01-01T00:00:00.000Z'), conv('b', '2026-01-01T01:00:00.000Z')]);
    api.post.and.returnValue(of(msg('m1', 'a', 'me')));

    const sent = await service.send('a', 'hello');

    expect(sent.id).toBe('m1');
    const [url, body] = api.post.calls.mostRecent().args as [string, { clientId: string; text: string }];
    expect(url).toBe('/chat/conversations/a/messages');
    expect(body.text).toBe('hello');
    expect(body.clientId.length).toBeGreaterThanOrEqual(8);
    expect(service.conversations().map((c) => c.id)).toEqual(['a', 'b']);
    expect(service.conversations()[0].lastMessageAt).toBe('2026-01-02T00:00:00.000Z');
    // My own message never counts as unread.
    expect(service.unreadCount()).toBe(0);
  });

  it('uses a different clientId for each separate send', async () => {
    service.conversations.set([conv('a', null)]);
    api.post.and.returnValue(of(msg('m1', 'a', 'me')));
    await service.send('a', 'one');
    await service.send('a', 'two');
    const ids = api.post.calls.allArgs().map((a) => (a[1] as { clientId: string }).clientId);
    expect(new Set(ids).size).toBe(2);
  });

  it('listMessages forwards the id cursors and a default page size', () => {
    api.get.and.returnValue(of([]));
    service.listMessages('c1', { beforeId: 'x' }).subscribe();
    expect(api.get).toHaveBeenCalledWith('/chat/conversations/c1/messages', { beforeId: 'x', afterId: undefined, limit: 30 });
    service.listMessages('c1', { afterId: 'y', limit: 100 }).subscribe();
    expect(api.get).toHaveBeenCalledWith('/chat/conversations/c1/messages', { beforeId: undefined, afterId: 'y', limit: 100 });
  });

  it('refreshing the inbox keeps older pages that were already loaded', () => {
    const page = Array.from({ length: 30 }, (_, i) => conv(`n${i}`, `2026-02-01T00:${String(59 - i).padStart(2, '0')}:00.000Z`));
    const older = conv('old', '2026-01-01T00:00:00.000Z');
    service.conversations.set([...page, older]);
    api.get.and.returnValue(of(page));

    service.listConversations().subscribe();

    expect(service.conversations().length).toBe(31);
    expect(service.conversations().at(-1)?.id).toBe('old');
  });

  it('a short first page replaces the list (nothing older exists)', () => {
    service.conversations.set([conv('a', '2026-01-01T00:00:00.000Z'), conv('gone', '2025-01-01T00:00:00.000Z')]);
    api.get.and.returnValue(of([conv('a', '2026-01-01T00:00:00.000Z')]));
    service.listConversations().subscribe();
    expect(service.conversations().map((c) => c.id)).toEqual(['a']);
    expect(service.hasMoreConversations()).toBeFalse();
  });

  it('setMuted calls the API and flags only that conversation', () => {
    service.conversations.set([conv('a', null), conv('b', null)]);
    api.put.and.returnValue(of({ muted: true }));
    service.setMuted('a', true).subscribe();
    expect(api.put).toHaveBeenCalledWith('/chat/conversations/a/mute', { muted: true });
    expect(service.conversations().map((c) => !!c.muted)).toEqual([true, false]);
  });

  it('hideConversation removes it from the inbox and clears its unread badge', () => {
    service.conversations.set([conv('a', null, 3), conv('b', null)]);
    service.unreadCount.set(3);
    api.delete.and.returnValue(of({}));
    service.hideConversation('a').subscribe();
    expect(api.delete).toHaveBeenCalledWith('/chat/conversations/a');
    expect(service.conversations().map((c) => c.id)).toEqual(['b']);
    expect(service.unreadCount()).toBe(0);
  });
});
