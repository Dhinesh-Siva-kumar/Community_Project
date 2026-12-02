import { z } from 'zod';
import { strongPassword } from '../../common/password';
import { usernameSchema } from '../../common/user-lookup';
import { HEARD_ABOUT_OPTIONS } from '../../common/dto/heard-about';

export const RegisterDto = z.object({
  user_name: usernameSchema(),
  display_name: z.string().min(1, 'Display name is required'),
  phone_no: z.string().min(1, 'Phone number is required'),
  password: strongPassword(),
  country_id: z.number().int().positive(),
  email: z.string().trim().email().optional(),
  // Optional on purpose: the mobile app and Google sign-up don't send it (web form requires it).
  heard_about: z.enum(HEARD_ABOUT_OPTIONS).optional(),
});

export const LoginDto = z.object({
  identifier: z.string().min(1, 'Username or email is required'),
  password: z.string().min(1, 'Password is required'),
});

export const ForgotPasswordDto = z.object({
  usernameOrEmail: z.string().min(1),
  phoneNumber: z.string().min(1),
});

export const ResetPasswordDto = z.object({
  usernameOrEmail: z.string().min(1),
  phoneNumber: z.string().min(1),
  otp: z.string().min(1),
  newPassword: strongPassword(),
});

export const RefreshTokenDto = z.object({
  refreshToken: z.string().min(1),
});

export const GoogleInitiateDto = z.object({
  credential: z.string().min(1, 'Google credential is required'),
  country_id: z.number().int().positive().optional(),
});

export const GoogleCompleteDto = z.object({
  credential: z.string().min(1, 'Google credential is required'),
  username: z
    .string()
    .min(3, 'Username must be at least 3 characters')
    .max(20, 'Username must not exceed 20 characters')
    .regex(/^[a-zA-Z0-9_]+$/, 'Username may only contain letters, numbers, and underscores'),
  country_id: z.number().int().positive().optional(),
});

export type RegisterDtoType = z.infer<typeof RegisterDto>;
export type LoginDtoType = z.infer<typeof LoginDto>;
export type ForgotPasswordDtoType = z.infer<typeof ForgotPasswordDto>;
export type ResetPasswordDtoType = z.infer<typeof ResetPasswordDto>;
export type RefreshTokenDtoType = z.infer<typeof RefreshTokenDto>;
export type GoogleInitiateDtoType = z.infer<typeof GoogleInitiateDto>;
export type GoogleCompleteDtoType = z.infer<typeof GoogleCompleteDto>;
