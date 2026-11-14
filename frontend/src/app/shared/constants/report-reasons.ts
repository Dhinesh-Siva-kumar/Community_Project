import { ReportReason } from '../../core/models';

export type { ReportReason };

export interface ReportReasonOption {
  value: ReportReason;
  labelKey: string;
  icon: string;
}

/** Single source of truth for every report UI (generic reports + Student Connect). */
export const REPORT_REASON_OPTIONS: ReportReasonOption[] = [
  { value: 'SPAM', labelKey: 'shared.report.reasons.spam', icon: 'bi-megaphone' },
  { value: 'FAKE_SCAM', labelKey: 'shared.report.reasons.fakeScam', icon: 'bi-shield-exclamation' },
  { value: 'INAPPROPRIATE_CONTENT', labelKey: 'shared.report.reasons.inappropriateContent', icon: 'bi-eye-slash' },
  { value: 'HARASSMENT', labelKey: 'shared.report.reasons.harassment', icon: 'bi-exclamation-octagon' },
  { value: 'COPYRIGHT', labelKey: 'shared.report.reasons.copyright', icon: 'bi-c-circle' },
  { value: 'OTHER', labelKey: 'shared.report.reasons.other', icon: 'bi-three-dots' },
];
