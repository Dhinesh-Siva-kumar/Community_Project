import db from '../../config/db';
import { env } from '../../config/env';
import { sendEmail } from '../../services/email.service';
import type { ContactDtoType } from './contact.dto';

interface ContactMessage {
  id: string;
  firstName: string;
  lastName: string;
  email: string;
  subject: string;
  message: string;
  status: string;
  createdAt: Date;
}

const SUBJECT_LABELS: Record<string, string> = {
  general: 'General Inquiry',
  question: 'Questions About the Platform',
  feedback: 'Feedback & Suggestions',
  partnership: 'Partnership / Collaboration',
  other: 'Others',
};

export async function create(
  dto: ContactDtoType,
  meta: { ip?: string; userAgent?: string },
): Promise<ContactMessage> {
  const [row] = await db('contact_messages')
    .insert({
      first_name: dto.firstName,
      last_name: dto.lastName,
      email: dto.email,
      subject: dto.subject,
      message: dto.message,
      ip: meta.ip,
      user_agent: meta.userAgent,
    })
    .returning(['id', 'first_name', 'last_name', 'email', 'subject', 'message', 'status', 'created_at']);

  // Fire-and-forget — sendEmail() already swallows its own errors, so a
  // notification failure never affects the submitter's response.
  void sendEmail({
    to: env.ADMIN_EMAIL ?? 'hello@tamilya.uk',
    subject: `New contact message from ${dto.firstName} ${dto.lastName}`,
    html: `
      <p><strong>From:</strong> ${dto.firstName} ${dto.lastName} (${dto.email})</p>
      <p><strong>Subject:</strong> ${SUBJECT_LABELS[dto.subject] ?? dto.subject}</p>
      <p><strong>Message:</strong></p>
      <p>${dto.message.replace(/\n/g, '<br/>')}</p>
    `,
    text: `From: ${dto.firstName} ${dto.lastName} (${dto.email})\nSubject: ${SUBJECT_LABELS[dto.subject] ?? dto.subject}\n\n${dto.message}`,
  });

  return {
    id: row.id,
    firstName: row.first_name,
    lastName: row.last_name,
    email: row.email,
    subject: row.subject,
    message: row.message,
    status: row.status,
    createdAt: row.created_at,
  };
}
