import bcrypt from 'bcryptjs';
import { OAuth2Client } from 'google-auth-library';
import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { generateTokenPair, verifyRefreshToken, hashRefreshToken, refreshTokenMatches, JwtPayload } from '../../services/token.service';
import { requestOtpDelivery, verifyOtp, getUserIdByPhone, isOtpVerified, clearOtp, shouldEchoOtp } from '../../services/otp.service';
import { logAudit } from '../../services/audit.service';
import * as notificationsService from '../notifications/notifications.service';
import { calculateProfileCompletion, getProfileCompletionBreakdown } from '../users/profile-completion';
import { env } from '../../config/env';
import { whereUserName, whereEmail, whereIdentifier } from '../../common/user-lookup';
import { invalidateAccountState } from '../../middleware/authenticate';
import { disconnectUser } from '../../services/notifications.gateway';
import { disconnectChatUser } from '../chat/chat.gateway';
import { disconnectCommunityUser } from '../posts/community.realtime';
import { isAdminRole } from '../../common/roles';
import type {
  RegisterDtoType,
  LoginDtoType,
  ForgotPasswordDtoType,
  ResetPasswordDtoType,
  GoogleInitiateDtoType,
  GoogleCompleteDtoType,
} from './auth.dto';

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
interface UserRow {
  id: string;
  email: string | null;
  user_name: string;
  display_name: string;
  phone_no: string | null;
  avatar: string | null;
  role: string;
  role_level: number;
  country_id: number | null;
  country: string;
  state_id?: number | null;
  state?: string | null;
  city_id?: number | null;
  location: string | null;
  pincode: string | null;
  interests: string[];
  professional_category: string | null;
  occupation: string | null;
  company: string | null;
  website: string | null;
  linkedin_url: string | null;
  bio: string | null;
  is_trusted: boolean;
  is_blocked: boolean;
  is_active: boolean;
  profile_completion: number;
  refresh_token: string | null;
  password: string | null;      // nullable — Google users have no password
  is_google: boolean;
  google_id: string | null;
  created_at: Date;
  updated_at: Date;
}

function toJwtPayload(user: UserRow): JwtPayload {
  return {
    sub: user.id,
    userName: user.user_name,
    role: user.role,
    roleLevel: user.role_level,
  };
}

/**
 * Maps a raw DB UserRow (snake_case) to the camelCase shape the frontend
 * User interface expects.  Pass an explicit `roleLevel` to override the
 * default (100 for ADMIN, 1 for everyone else).
 */
function toClientUser(user: UserRow, roleLevel?: number): object {
  return {
    id:                   user.id,
    email:                user.email,
    userName:             user.user_name,
    displayName:          user.display_name,
    phoneNo:              user.phone_no,
    avatar:               user.avatar,
    role:                 user.role,
    roleLevel:            roleLevel ?? (user.role === 'ADMIN' ? 100 : user.role === 'SUPER_ADMIN' ? 200 : 1),
    countryId:            user.country_id,
    country:              user.country,
    location:             user.location,
    pincode:              user.pincode,
    interests:            user.interests,
    professionalCategory: user.professional_category,
    occupation:           user.occupation,
    company:              user.company,
    website:              user.website,
    linkedinUrl:          user.linkedin_url,
    bio:                  user.bio,
    isTrusted:            user.is_trusted,
    isBlocked:            user.is_blocked,
    isActive:             user.is_active,
    // Derived from the live row, not the stored column (see profile-completion.ts).
    profileCompletion:    calculateProfileCompletion(user),
    profileCompletionBreakdown: getProfileCompletionBreakdown(user),
    createdAt:            String(user.created_at),
    updatedAt:            String(user.updated_at),
  };
}

/**
 * Shared sign-in gate for password and Google logins. Admin deactivation sets
 * is_active=false; an account in that state (or blocked) gets no tokens.
 */
function assertCanSignIn(user: UserRow): void {
  if (user.is_blocked) throw new AppError(403, 'Your account has been blocked', 'ACCOUNT_HAS_BEEN_BLOCKED');
  if (user.is_active === false) throw new AppError(403, 'Your account has been deactivated', 'ACCOUNT_DEACTIVATED');
}

// ---------------------------------------------------------------------------
// checkPhoneExists
// ---------------------------------------------------------------------------
export async function checkPhoneExists(phone: string): Promise<boolean> {
  const user = await db('users').where({ phone_no: phone }).first();
  return !!user;
}

// ---------------------------------------------------------------------------
// register
// ---------------------------------------------------------------------------
export async function register(dto: RegisterDtoType) {
  // Check username uniqueness
  const existingUser = await whereUserName(db('users'), dto.user_name).first();
  if (existingUser) throw new AppError(409, 'Username already taken', 'USERNAME_ALREADY_TAKEN');

  // Check email uniqueness if provided
  if (dto.email) {
    const existingEmail = await whereEmail(db('users'), dto.email).first();
    if (existingEmail) throw new AppError(409, 'Email already registered', 'EMAIL_ALREADY_REGISTERED');
  }

  // Check phone uniqueness (safety net — primary check is in send-otp)
  if (dto.phone_no) {
    const existingPhone = await db('users').where({ phone_no: dto.phone_no }).first();
    if (existingPhone) throw new AppError(409, 'Mobile number already registered with another account', 'MOBILE_NUMBER_ALREADY_REGISTERED');

    if (!isOtpVerified(dto.phone_no)) {
      throw new AppError(400, 'Please verify your mobile number with the OTP before registering.', 'PHONE_NOT_VERIFIED');
    }
  }

  const hashedPassword = await bcrypt.hash(dto.password, 12);
  const countryName = await lookupCountryName(dto.country_id);

  const [user] = await db('users')
    .insert({
      user_name:    dto.user_name.trim(),
      display_name: dto.display_name,
      phone_no:     dto.phone_no,
      password:     hashedPassword,
      country_id:   dto.country_id,
      country:      countryName,
      email:        dto.email ?? null,
      heard_about:  dto.heard_about ?? null,
      role_level:   1,
    })
    .returning('*');
  // Phone, country and email are known at sign-up — store the real starting
  // percentage instead of leaving the column at its default 0.
  await db('users').where({ id: (user as UserRow).id })
    .update({ profile_completion: calculateProfileCompletion(user as UserRow) });

  const tokens = generateTokenPair(toJwtPayload(user as UserRow));

  await db('users').where({ id: (user as UserRow).id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

  if (dto.phone_no) clearOtp(dto.phone_no);

  // Enrol the new user in any active default communities they qualify for
  await autoJoinDefaultCommunities((user as UserRow).id, countryName);

  await logAudit((user as UserRow).id, 'USER_REGISTER', undefined, 'users', (user as UserRow).id);
  await notificationsService.create(
    (user as UserRow).id, 'WELCOME',
    'Welcome to Tamilya! Complete your profile and join a community to get started.',
    undefined,
    undefined,
    {},
  );

  return {
    ...tokens,
    user: toClientUser(user as UserRow, 1),
  };
}

// ---------------------------------------------------------------------------
// login
// ---------------------------------------------------------------------------
export async function login(dto: LoginDtoType) {
  // Username OR email, both case-insensitive
  const user = await whereIdentifier(db('users'), dto.identifier).first() as UserRow | undefined;

  if (!user) throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');

  // Guard: Google-only accounts have no password
  if (!user.password) {
    throw new AppError(401, 'This account uses Google sign-in. Please use the "Continue with Google" button to sign in.', 'ACCOUNT_USES_GOOGLE_SIGN');
  }

  const isPasswordValid = await bcrypt.compare(dto.password, user.password);
  if (!isPasswordValid) throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');

  assertCanSignIn(user);

  const tokens = generateTokenPair(toJwtPayload(user));
  await db('users').where({ id: user.id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

  await logAudit(user.id, 'USER_LOGIN', undefined, 'users', user.id);

  return {
    ...tokens,
    user: toClientUser(user),
  };
}

// ---------------------------------------------------------------------------
// adminLogin
// ---------------------------------------------------------------------------
export async function adminLogin(dto: LoginDtoType) {
  const user = await whereIdentifier(db('users'), dto.identifier).first() as UserRow | undefined;

  if (!user) throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');

  if (!user.password) {
    throw new AppError(401, 'This account uses Google sign-in and cannot access the admin panel.', 'ACCOUNT_USES_GOOGLE_SIGN_2');
  }

  const isPasswordValid = await bcrypt.compare(dto.password, user.password);
  if (!isPasswordValid) throw new AppError(401, 'Invalid credentials', 'INVALID_CREDENTIALS');

  if (!isAdminRole(user.role)) throw new AppError(403, 'Access denied. Admin only.', 'ACCESS_DENIED_ADMIN_ONLY');
  assertCanSignIn(user);

  const tokens = generateTokenPair(toJwtPayload(user));
  await db('users').where({ id: user.id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

  await logAudit(user.id, 'USER_LOGIN', { adminPanel: true }, 'users', user.id);

  return {
    ...tokens,
    user: toClientUser(user, user.role === 'SUPER_ADMIN' ? 200 : 100),
  };
}

// ---------------------------------------------------------------------------
// checkUsername
// ---------------------------------------------------------------------------
export async function checkUsername(username: string): Promise<{ exists: boolean }> {
  const user = await whereUserName(db('users'), username).first();
  return { exists: !!user };
}

// ---------------------------------------------------------------------------
// lookupUser
// ---------------------------------------------------------------------------
export async function lookupUser(query: string): Promise<{ found: boolean; dialCode?: string; countryName?: string }> {
  const row = await db('users')
    .leftJoin('master_countries', 'users.country_id', 'master_countries.id')
    .where(function () {
      this.whereRaw('LOWER(users.user_name) = LOWER(?)', [query.trim()])
        .orWhereRaw('LOWER(users.email) = LOWER(?)', [query.trim()]);
    })
    .select('users.id', 'master_countries.dial_code', 'master_countries.name as country_name')
    .first() as { id: string; dial_code: string | null; country_name: string | null } | undefined;

  if (!row) return { found: false };

  return {
    found: true,
    dialCode: row.dial_code ?? undefined,
    countryName: row.country_name ?? undefined,
  };
}

// ---------------------------------------------------------------------------
// forgotPasswordSendOtp
// ---------------------------------------------------------------------------
export async function forgotPasswordSendOtp(dto: ForgotPasswordDtoType): Promise<{ success: boolean; message: string; devOtp?: string }> {
  const user = await whereIdentifier(db('users'), dto.usernameOrEmail)
    .andWhere({ phone_no: dto.phoneNumber })
    .first() as UserRow | undefined;

  const result: { success: boolean; message: string; devOtp?: string } = {
    success: true,
    message: 'If the details match an account, an OTP has been sent.',
  };

  // Same response whether or not the account exists, so this endpoint cannot
  // be used to enumerate usernames/emails/phones.
  // Blocked or deactivated accounts can't be recovered this way (an admin must restore them).
  if (!user || user.is_blocked || user.is_active === false) return result;

  const otp = await requestOtpDelivery(dto.phoneNumber, user.id);

  // Echoed only in development, or under the explicit OTP_ECHO_ON_SCREEN bridge while no sender is configured.
  if (shouldEchoOtp()) {
    result.devOtp = otp;
  }

  return result;
}

// ---------------------------------------------------------------------------
// resetPasswordVerify
// ---------------------------------------------------------------------------
export async function resetPasswordVerify(dto: ResetPasswordDtoType): Promise<{ success: boolean; message: string }> {
  const userId = getUserIdByPhone(dto.phoneNumber);
  if (!userId) throw new AppError(400, 'OTP session expired. Please request a new OTP.', 'OTP_SESSION_EXPIRED_REQUEST');

  const otpResult = verifyOtp(dto.phoneNumber, dto.otp);
  if (!otpResult.success) {
    throw new AppError(400, otpResult.message, 'OTP_VERIFICATION_FAILED');
  }

  const target = await db('users').where({ id: userId }).first('is_blocked', 'is_active') as { is_blocked: boolean; is_active: boolean } | undefined;
  if (!target || target.is_blocked || target.is_active === false) {
    clearOtp(dto.phoneNumber);
    throw new AppError(403, 'This account cannot be recovered. Please contact support.', 'ACCOUNT_NOT_RECOVERABLE');
  }

  const hashedPassword = await bcrypt.hash(dto.newPassword, 12);
  // Revoke existing sessions: a reset must invalidate any refresh token an attacker may
  // hold, and drop open sockets / the cached account state, same as an admin reset.
  await db('users').where({ id: userId }).update({ password: hashedPassword, refresh_token: null });
  invalidateAccountState(userId);
  disconnectUser(userId);
  disconnectChatUser(userId);
  disconnectCommunityUser(userId);

  clearOtp(dto.phoneNumber);

  await logAudit(userId, 'PASSWORD_RESET', { selfService: true }, 'users', userId);

  return { success: true, message: 'Password updated successfully' };
}

// ---------------------------------------------------------------------------
// refreshToken
// ---------------------------------------------------------------------------
export async function refreshToken(rawToken: string) {
  try {
    const payload = verifyRefreshToken(rawToken);

    const user = await db('users').where({ id: payload.sub }).first() as UserRow | undefined;

    if (!user || !refreshTokenMatches(user.refresh_token, rawToken)) {
      throw new AppError(401, 'Invalid refresh token', 'INVALID_REFRESH_TOKEN');
    }
    if (user.is_blocked || user.is_active === false) {
      await db('users').where({ id: user.id }).update({ refresh_token: null });
      throw new AppError(403, 'Your account has been blocked', 'ACCOUNT_HAS_BEEN_BLOCKED');
    }

    const tokens = generateTokenPair(toJwtPayload(user));
    await db('users').where({ id: user.id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

    return tokens;
  } catch (err) {
    if (err instanceof AppError) throw err;
    throw new AppError(401, 'Invalid refresh token', 'INVALID_REFRESH_TOKEN');
  }
}

// ---------------------------------------------------------------------------
// logout
// ---------------------------------------------------------------------------
export async function logout(userId: string): Promise<void> {
  await db('users').where({ id: userId }).update({ refresh_token: null });
  await logAudit(userId, 'USER_LOGOUT', undefined, 'users', userId);
}

// ---------------------------------------------------------------------------
// getProfile
// ---------------------------------------------------------------------------
export async function getProfile(userId: string) {
  const user = await db('users').where({ id: userId }).first() as UserRow | undefined;

  if (!user) throw new AppError(401, 'User not found', 'USER_FOUND');

  return toClientUser(user);
}

// ---------------------------------------------------------------------------
// Google OAuth helpers
// ---------------------------------------------------------------------------

let googleClient: OAuth2Client | null = null;

function getGoogleClient(): OAuth2Client {
  if (!env.GOOGLE_CLIENT_ID) {
    throw new AppError(500, 'Google authentication is not configured on this server.', 'GOOGLE_AUTHENTICATION_CONFIGURED_SERVER');
  }
  if (!googleClient) {
    googleClient = new OAuth2Client(env.GOOGLE_CLIENT_ID);
  }
  return googleClient;
}

async function verifyGoogleToken(credential: string) {
  const client = getGoogleClient();
  try {
    const ticket = await client.verifyIdToken({
      idToken: credential,
      audience: env.GOOGLE_CLIENT_ID,
    });
    const payload = ticket.getPayload();
    if (!payload) throw new AppError(400, 'Invalid Google credential. Please try again.', 'INVALID_GOOGLE_CREDENTIAL');
    // An unverified Google e-mail must not become the e-mail on one of our accounts.
    if (payload.email && payload.email_verified === false) {
      throw new AppError(400, 'Your Google email address is not verified.', 'GOOGLE_EMAIL_NOT_VERIFIED');
    }
    return payload;
  } catch (err) {
    if (err instanceof AppError) throw err;
    // Log the raw error so it's visible in server logs for debugging
    console.error('[Google OAuth] Token verification failed:', (err as Error).message);
    throw new AppError(401, 'Google sign-in failed. Please try again.', 'GOOGLE_SIGN_FAILED');
  }
}

function deriveUsername(email: string, name?: string): string {
  const source = email ? email.split('@')[0] : (name ?? 'user');
  const clean = source.replace(/[^a-zA-Z0-9_]/g, '').slice(0, 20).toLowerCase();
  return clean || 'user';
}

async function findAvailableUsername(base: string): Promise<string | null> {
  const truncated = base.slice(0, 20);
  const existing = await whereUserName(db('users'), truncated).first();
  if (!existing) return truncated;

  for (let i = 1; i <= 99; i++) {
    const suffix = String(i);
    const candidate = base.slice(0, 20 - suffix.length) + suffix;
    const row = await whereUserName(db('users'), candidate).first();
    if (!row) return candidate;
  }
  return null;
}

/**
 * Looks up the human-readable country name from master_countries by ID.
 * Falls back to 'United Kingdom' (the column's DB default) when the ID is
 * absent or not found, so the `country` string column is always populated.
 */
async function lookupCountryName(countryId: number | null | undefined): Promise<string> {
  if (!countryId) return 'United Kingdom';
  const row = await db('master_countries').where({ id: countryId }).select('name').first() as { name: string } | undefined;
  return row?.name ?? 'United Kingdom';
}

// ---------------------------------------------------------------------------
// Private helper — enrol a newly-created user in every active default
// community they are eligible for (global communities, or private communities
// whose country matches the user's country).
// Uses a batch insert with ON CONFLICT ignore so it is always idempotent.
// ---------------------------------------------------------------------------
async function autoJoinDefaultCommunities(userId: string, userCountry: string): Promise<void> {
  const defaults = await db('communities')
    .where({ is_default: true, is_active: true })
    .select('id', 'is_global', 'is_private', 'country');

  const rows = (defaults as Array<{ id: string; is_global: boolean; is_private: boolean; country: string | null }>)
    .filter((c) => c.is_global || (c.is_private && c.country === userCountry))
    .map((c) => ({ user_id: userId, community_id: c.id }));

  if (rows.length === 0) return;

  await db('community_members').insert(rows).onConflict(['user_id', 'community_id']).ignore();
}

// ---------------------------------------------------------------------------
// googleInitiate
// Verifies the GIS credential and either:
//   a) Logs the user in (existing Google account)
//   b) Returns 409 if email already registered via normal auth
//   c) Auto-creates account if derived username is available → returns tokens
//   d) Returns { needsUsername: true, suggestedUsername } when derived
//      username has a conflict → frontend prompts user to pick
// ---------------------------------------------------------------------------
export async function googleInitiate(dto: GoogleInitiateDtoType) {
  const payload = await verifyGoogleToken(dto.credential);
  const googleId = payload.sub;
  const email = payload.email ?? null;
  const name = payload.name ?? payload.given_name ?? 'User';

  // (a) Existing Google account → login
  const existingGoogle = await db('users').where({ google_id: googleId }).first() as UserRow | undefined;
  if (existingGoogle) {
    assertCanSignIn(existingGoogle);
    const tokens = generateTokenPair(toJwtPayload(existingGoogle));
    await db('users').where({ id: existingGoogle.id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });
    await logAudit(existingGoogle.id, 'USER_LOGIN', { google: true }, 'users', existingGoogle.id);
    return {
      needsUsername: false as const,
      isNewUser:     false as const,
      ...tokens,
      user: toClientUser(existingGoogle, 1),
    };
  }

  // (b) Email already registered via normal auth → 409
  if (email) {
    const existingEmail = await whereEmail(db('users'), email).first() as UserRow | undefined;
    if (existingEmail && !existingEmail.is_google) {
      throw new AppError(409, 'An account with this email already exists. Please sign in with your password.', 'ACCOUNT_EMAIL_ALREADY_EXISTS');
    }
  }

  // (c) / (d) Derive username and check availability
  const base = deriveUsername(email ?? '', name);
  const availableUsername = await findAvailableUsername(base);

  if (!availableUsername) {
    // Extremely rare — let user pick freely
    return { needsUsername: true as const, suggestedUsername: base };
  }

  // If the base was taken, availableUsername is a numbered variant → prompt user
  if (availableUsername !== base) {
    return { needsUsername: true as const, suggestedUsername: availableUsername };
  }

  // (c) Base username is free → auto-create silently
  const countryName = await lookupCountryName(dto.country_id);
  const [user] = await db('users')
    .insert({
      user_name:    availableUsername,
      display_name: name,
      email,
      google_id:    googleId,
      is_google:    true,
      password:     null,
      role_level:   1,
      country_id:   dto.country_id ?? null,
      country:      countryName,
    })
    .returning('*');

  const tokens = generateTokenPair(toJwtPayload(user as UserRow));
  await db('users').where({ id: (user as UserRow).id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

  // Enrol the new user in any active default communities they qualify for
  await autoJoinDefaultCommunities((user as UserRow).id, countryName);

  await logAudit((user as UserRow).id, 'USER_REGISTER', { google: true }, 'users', (user as UserRow).id);
  await notificationsService.create(
    (user as UserRow).id, 'WELCOME',
    'Welcome to Tamilya! Complete your profile and join a community to get started.',
    undefined,
    undefined,
    {},
  );

  return {
    needsUsername: false as const,
    isNewUser:     true as const,
    ...tokens,
    user: toClientUser(user as UserRow, 1),
  };
}

// ---------------------------------------------------------------------------
// googleComplete
// Called when the user has chosen a username after googleInitiate returned
// needsUsername: true. Re-verifies the credential, validates username, creates.
// ---------------------------------------------------------------------------
export async function googleComplete(dto: GoogleCompleteDtoType) {
  const payload = await verifyGoogleToken(dto.credential);
  const googleId = payload.sub;
  const email = payload.email ?? null;
  const name = payload.name ?? payload.given_name ?? 'User';

  // If the account was created between initiate and complete, just log in
  const existingGoogle = await db('users').where({ google_id: googleId }).first() as UserRow | undefined;
  if (existingGoogle) {
    assertCanSignIn(existingGoogle);
    const tokens = generateTokenPair(toJwtPayload(existingGoogle));
    await db('users').where({ id: existingGoogle.id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });
    await logAudit(existingGoogle.id, 'USER_LOGIN', { google: true }, 'users', existingGoogle.id);
    return {
      isNewUser: false as const,
      ...tokens,
      user: toClientUser(existingGoogle, 1),
    };
  }

  // Username uniqueness check
  const existingUsername = await whereUserName(db('users'), dto.username).first();
  if (existingUsername) throw new AppError(409, 'Username already taken. Please choose a different one.', 'USERNAME_ALREADY_TAKEN_CHOOSE');

  // Email conflict (should have been caught in initiate, but double-check)
  if (email) {
    const existingEmail = await whereEmail(db('users'), email).first() as UserRow | undefined;
    if (existingEmail) throw new AppError(409, 'An account with this email already exists.', 'ACCOUNT_EMAIL_ALREADY_EXISTS_2');
  }

  const countryName = await lookupCountryName(dto.country_id);
  const [user] = await db('users')
    .insert({
      user_name:    dto.username,
      display_name: name,
      email,
      google_id:    googleId,
      is_google:    true,
      password:     null,
      role_level:   1,
      country_id:   dto.country_id ?? null,
      country:      countryName,
    })
    .returning('*');

  const tokens = generateTokenPair(toJwtPayload(user as UserRow));
  await db('users').where({ id: (user as UserRow).id }).update({ refresh_token: hashRefreshToken(tokens.refreshToken), last_active_at: db.fn.now() });

  // Enrol the new user in any active default communities they qualify for
  await autoJoinDefaultCommunities((user as UserRow).id, countryName);

  await logAudit((user as UserRow).id, 'USER_REGISTER', { google: true }, 'users', (user as UserRow).id);
  await notificationsService.create(
    (user as UserRow).id, 'WELCOME',
    'Welcome to Tamilya! Complete your profile and join a community to get started.',
    undefined,
    undefined,
    {},
  );

  return {
    isNewUser: true as const,
    ...tokens,
    user: toClientUser(user as UserRow, 1),
  };
}
