import crypto from 'crypto';
import { env } from '../config/env';
import { AppError } from '../middleware/errorHandler';
import { sendWhatsAppMessage, sendSmsMessage } from './whatsapp.service';
import { t } from './i18n.service';

interface OtpEntry {
  otp: string;
  expiresAt: number;
  attempts: number;
  lastSentAt: number;
  verified: boolean;
  userId?: string;
}

// In-memory store: key = phone/email
const store = new Map<string, OtpEntry>();

// Failed-guess tracking survives OTP regeneration and entry deletion. Without
// it, exhausting the attempts (which deletes the entry) let an attacker request
// a fresh OTP at once and keep guessing without limit.
const LOCKOUT_MS = 15 * 60 * 1000;
const failures = new Map<string, { count: number; lockedUntil: number }>();

function assertNotLocked(key: string): void {
  const f = failures.get(key);
  if (!f) return;
  if (f.lockedUntil > Date.now()) {
    const minutes = Math.ceil((f.lockedUntil - Date.now()) / 60000);
    throw new AppError(429, `Too many failed attempts. Try again in ${minutes} minute(s).`, 'OTP_LOCKED');
  }
  if (f.lockedUntil) failures.delete(key); // lock elapsed
}

// Periodic cleanup so abandoned entries don't accumulate in memory.
setInterval(() => {
  const now = Date.now();
  for (const [k, e] of store) if (now > e.expiresAt) store.delete(k);
  for (const [k, f] of failures) if (f.lockedUntil && f.lockedUntil < now) failures.delete(k);
}, 5 * 60 * 1000).unref();

export function generateOtp(key: string, userId?: string): string {
  assertNotLocked(key);
  const existing = store.get(key);
  if (existing) {
    const cooldownMs = env.OTP_RESEND_COOLDOWN_SECONDS * 1000;
    const elapsedMs = Date.now() - existing.lastSentAt;
    if (elapsedMs < cooldownMs) {
      const waitSeconds = Math.ceil((cooldownMs - elapsedMs) / 1000);
      throw new AppError(
        429,
        `Please wait ${waitSeconds}s before requesting another OTP.`,
        'OTP_RESEND_TOO_SOON',
      );
    }
  }

  const otp = crypto.randomInt(100000, 1000000).toString();
  const expiresAt = Date.now() + env.OTP_EXPIRES_MINUTES * 60 * 1000;
  store.set(key, { otp, expiresAt, attempts: 0, lastSentAt: Date.now(), verified: false, userId });
  return otp;
}

/** Alias used by auth flow for phone-based OTP with an associated user ID. */
export function sendOtp(phone: string, userId?: string): string {
  return generateOtp(phone, userId);
}

/** True once real delivery (WhatsApp and/or SMS via Twilio) is configured. */
export function isDeliveryConfigured(): boolean {
  const hasWhatsApp = !!(env.TWILIO_ACCOUNT_SID && env.TWILIO_AUTH_TOKEN && env.TWILIO_WHATSAPP_FROM);
  const hasSms = !!(env.TWILIO_ACCOUNT_SID && env.TWILIO_AUTH_TOKEN && env.TWILIO_SMS_FROM);
  return hasWhatsApp || hasSms;
}

/**
 * Whether the API may return the OTP to the caller (shown as `devOtp` on screen):
 * always in development, and in other environments only while the opt-in
 * OTP_ECHO_ON_SCREEN bridge is set AND no real sender is configured, so
 * configuring Twilio switches it off even if the flag is left in place.
 */
export function shouldEchoOtp(): boolean {
  return env.NODE_ENV === 'development' || (env.OTP_ECHO_ON_SCREEN && !isDeliveryConfigured());
}

/**
 * Delivers the OTP to the recipient via WhatsApp (Twilio), falling back to a
 * plain SMS (also Twilio) if the WhatsApp send fails and an SMS sender is
 * configured. Logs to the console instead when no Twilio credentials are
 * configured at all, so the flow still works (with the code surfaced via
 * `devOtp`, see otp.router.ts/auth.service.ts) even before Twilio is set up.
 * This is the single swap point for the delivery channel.
 */
export async function deliverOtp(mobile: string, otp: string): Promise<void> {
  const hasWhatsApp = !!(env.TWILIO_ACCOUNT_SID && env.TWILIO_AUTH_TOKEN && env.TWILIO_WHATSAPP_FROM);
  const hasSms = !!(env.TWILIO_ACCOUNT_SID && env.TWILIO_AUTH_TOKEN && env.TWILIO_SMS_FROM);

  if (!hasWhatsApp && !hasSms) {
    // Never write codes to logs outside local development.
    if (env.NODE_ENV === 'development') console.log(`[OTP] ${mobile} → ${otp}`);
    return;
  }

  const smsBody = t('otp.text', { otp, minutes: env.OTP_EXPIRES_MINUTES });

  if (hasWhatsApp) {
    try {
      await sendWhatsAppMessage(mobile, t('otp.whatsapp', { otp, minutes: env.OTP_EXPIRES_MINUTES }));
      return;
    } catch (err) {
      console.warn('[OTP] WhatsApp delivery failed, falling back to SMS if configured.');
      if (!hasSms) {
        throw new AppError(
          503,
          'Failed to send verification code via WhatsApp. Please try again shortly.',
          'OTP_DELIVERY_FAILED',
        );
      }
    }
  }

  try {
    await sendSmsMessage(mobile, smsBody);
  } catch (err) {
    throw new AppError(
      503,
      'Failed to send verification code via WhatsApp or SMS. Please try again shortly.',
      'OTP_DELIVERY_FAILED',
    );
  }
}

/**
 * Generates and delivers an OTP in one step. If delivery fails, the
 * just-created entry is invalidated so the resend cooldown doesn't punish
 * the caller for an OTP they never received.
 */
export async function requestOtpDelivery(phone: string, userId?: string): Promise<string> {
  const otp = sendOtp(phone, userId);
  try {
    await deliverOtp(phone, otp);
  } catch (err) {
    invalidateOtps(phone);
    throw err;
  }
  return otp;
}

export function getUserIdByPhone(phone: string): string | null {
  return store.get(phone)?.userId ?? null;
}

export function verifyOtp(key: string, otp: string): { success: boolean; message: string } {
  const entry = store.get(key);
  if (!entry) return { success: false, message: 'OTP not found or expired' };

  if (Date.now() > entry.expiresAt) {
    store.delete(key);
    return { success: false, message: 'OTP has expired' };
  }

  const fail = failures.get(key) ?? { count: 0, lockedUntil: 0 };
  if (fail.lockedUntil > Date.now()) {
    return { success: false, message: 'Too many failed attempts' };
  }

  const a = Buffer.from(entry.otp);
  const b = Buffer.from(String(otp));
  const matches = a.length === b.length && crypto.timingSafeEqual(a, b);

  if (!matches) {
    fail.count += 1;
    if (fail.count >= env.OTP_MAX_ATTEMPTS) {
      store.delete(key);
      fail.lockedUntil = Date.now() + LOCKOUT_MS;
      failures.set(key, fail);
      return { success: false, message: 'Too many failed attempts' };
    }
    failures.set(key, fail);
    return { success: false, message: 'Invalid OTP' };
  }

  failures.delete(key);
  entry.verified = true;
  return { success: true, message: 'OTP verified successfully' };
}

/** True only if `key` has a verified, not-yet-expired OTP session. */
export function isOtpVerified(key: string): boolean {
  const entry = store.get(key);
  if (!entry) return false;
  if (Date.now() > entry.expiresAt) {
    store.delete(key);
    return false;
  }
  return entry.verified;
}

export function clearOtp(key: string): void {
  store.delete(key);
}

export function invalidateOtps(key: string): void {
  store.delete(key);
}
