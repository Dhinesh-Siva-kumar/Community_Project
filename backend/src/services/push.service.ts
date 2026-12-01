import db from '../config/db';
import { env } from '../config/env';

type Messaging = import('firebase-admin/messaging').Messaging;

let messaging: Messaging | null | undefined;

// Lazily initialised so the server (and tests) run without Firebase configured.
function getFcm(): Messaging | null {
  if (messaging !== undefined) return messaging;
  messaging = null;
  const raw = env.FCM_SERVICE_ACCOUNT_JSON;
  if (!raw) return messaging;
  try {
    const json = raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
    /* eslint-disable @typescript-eslint/no-require-imports */
    const appMod = require('firebase-admin/app') as typeof import('firebase-admin/app');
    const msgMod = require('firebase-admin/messaging') as typeof import('firebase-admin/messaging');
    /* eslint-enable @typescript-eslint/no-require-imports */
    const app = appMod.getApps().length
      ? appMod.getApp()
      : appMod.initializeApp({ credential: appMod.cert(JSON.parse(json)) });
    messaging = msgMod.getMessaging(app);
  } catch (err) {
    console.error('[Push] Failed to initialise Firebase:', err instanceof Error ? err.message : err);
  }
  return messaging;
}

export interface PushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

/** Fire-and-forget push to every registered device of a user. Never throws. */
export async function sendPushToUser(userId: string, payload: PushPayload): Promise<void> {
  try {
    const fcm = getFcm();
    if (!fcm) return;

    const rows = await db('device_tokens').where({ user_id: userId }).select('token') as Array<{ token: string }>;
    if (rows.length === 0) return;

    const tokens = rows.map((r) => r.token);
    const res = await fcm.sendEachForMulticast({
      tokens,
      notification: { title: payload.title, body: payload.body },
      data: payload.data,
      android: { priority: 'high' },
      // iOS: deliver immediately with sound; apns-priority 10 = send now.
      apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } },
    });

    const dead = tokens.filter((_, i) => {
      const code = res.responses[i]?.error?.code;
      return !!code && DEAD_TOKEN_CODES.has(code);
    });
    if (dead.length > 0) await db('device_tokens').whereIn('token', dead).delete();
  } catch (err) {
    console.error('[Push] Send failed:', err instanceof Error ? err.message : err);
  }
}
