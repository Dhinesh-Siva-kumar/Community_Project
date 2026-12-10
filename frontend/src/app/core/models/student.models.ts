// ============================================================
// Student Connect & Mentor (see STUDENT_CONNECT_SPEC.md)
// ============================================================
export type StudentConnectModel = 'CONTACT_SHARING' | 'IN_APP_CHAT';

export interface StudentConnectConfig {
  model: StudentConnectModel;
  chatEnabled: boolean;
  paidMentoringSelectable: boolean;
  /** Category → guidance-area keys. Server-driven so new areas need no redesign. */
  guidanceAreaGroups?: Record<string, string[]>;
}

/** prospective = planning to study abroad (no verification, never a mentor, not listed in discovery). */
export type GraduateStatus = 'prospective' | 'current_student' | 'graduate';
/** none = ordinary student; only `verified` is ever shown as a Verified Student Mentor. */
export type MentorStatus = 'none' | 'pending' | 'verified' | 'rejected' | 'inactive';
export type AvailabilityStatus = 'available' | 'busy' | 'unavailable';
/** How closely a result matches the selected destination/university/course. */
export type MatchLevel = 'course' | 'university' | 'city' | 'country' | 'other';

export type StudyLevel = "Bachelor's" | "Master's" | 'PhD' | 'Diploma';
export type MentoringType = 'free_chat' | 'paid_chat' | 'paid_call';
export type VerificationStatus = 'pending' | 'verified';
export type ReportReason = 'SPAM' | 'FAKE_SCAM' | 'INAPPROPRIATE_CONTENT' | 'HARASSMENT' | 'COPYRIGHT' | 'OTHER';
export type StudentReportReason = ReportReason;

export interface StudentProfile {
  id: string;
  userId: string;
  firstName: string;
  photoUrl?: string | null;
  countryId: number;
  regionId?: number | null;
  cityId?: number | null;
  cityFreeText?: string | null;
  universityId?: number | null;
  universityFreeText?: string | null;
  course: string;
  courseId?: number | null;
  studyLevel: StudyLevel;
  yearOfStudy: string;
  graduateStatus: GraduateStatus;
  languages: string[];
  shortIntro: string;
  previousCountryId?: number | null;
  academicBackground?: string | null;
  areasOfHelp: string[];
  mentorAvailable: boolean;
  mentorStatus: MentorStatus;
  /** Owner / admin views only. */
  mentorRejectionReason?: string | null;
  mentorVerifiedAt?: string | null;
  mentorBio?: string | null;
  guidanceAreas: string[];
  availabilityStatus: AvailabilityStatus | null;
  mentoringType: MentoringType | null;
  consultationPrice?: number | null;
  verificationStatus: VerificationStatus;
  verificationMethod?: string | null;
  lastRejectionReason?: string | null;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
  /** Joined master-data names (present on the owner's view, search results and public profiles). */
  regionName?: string | null;
  cityName?: string | null;
  /** Owner's own view only (GET /student-connect/me). */
  universityName?: string | null;
  countryName?: string | null;
  previousCountryName?: string | null;
  /** Attached proof of student status — metadata only; the file is fetched via
   * StudentConnectService.openVerificationDocument(). Owner/admin views only. */
  verificationDocument?: StudentVerificationDocument | null;
}

export interface StudentVerificationDocument {
  name: string;
  mimeType: string;
}

export interface UploadedVerificationDocument extends StudentVerificationDocument {
  /** Opaque reference sent back on register/update. */
  document: string;
  size: number;
}

/** Search-result / directory shape — adds derived fields the profile row
 * itself doesn't carry (joined display names, viewer-relative state). */
export interface StudentDirectoryEntry extends StudentProfile {
  universityName?: string | null;
  countryName?: string | null;
  /** Null when no destination/university/course was selected. */
  matchLevel?: MatchLevel | null;
  isConnected: boolean;
  isSaved: boolean;
}

/** Public profile view shape — email/phone only ever present under the
 * Contact Sharing model once connected; chatUnlocked only under In-App Chat. */
export interface StudentPublicProfile extends StudentDirectoryEntry {
  email?: string;
  phone?: string;
  chatUnlocked?: boolean;
}

export interface StudentConnectionRequest {
  id: string;
  fromUserId: string;
  toUserId: string;
  message: string;
  /** Guidance-area key the sender wants help with. */
  topic?: string | null;
  status: 'pending' | 'accepted' | 'declined';
  createdAt: string;
  respondedAt?: string | null;
  firstName?: string;
  course?: string;
  photoUrl?: string | null;
  verified?: boolean;
}

export interface StudentConnection {
  id: string;
  userAId: string;
  userBId: string;
  connectedAt: string;
  otherUserId?: string;
  firstName?: string | null;
  course?: string | null;
  photoUrl?: string | null;
  verified?: boolean;
}

/** Public, aggregate-only counts for the Student Connect landing. */
export interface StudentConnectShowcase {
  students: number;
  verified: number;
  mentors: number;
  countries: number;
  universities: number;
  /** Newest students (max 4), initial + photo only — for avatar stacks. */
  recentStudents?: { initial: string; photo: string | null }[];
}

export interface StudentReport {
  id: string;
  status: string;
}

// ── Admin — Student Verification (Approval page tab) ──
export interface StudentVerificationQueueRow extends StudentProfile {
  /** NEEDS_INFO = admin requested more info; waiting on the student. */
  status: 'PENDING' | 'NEEDS_INFO';
  /** Which queue the row came from: profile verification or a mentor application. */
  queueType?: 'student' | 'mentor';
  user: { id: string; userName?: string; displayName?: string; avatar?: string | null };
  displayName: string;
  avatar: string | null;
  email?: string | null;
  universityName: string | null;
  countryName: string | null;
  previousCountryName?: string | null;
  regionName?: string | null;
  cityName?: string | null;
}

// ── Admin — Student Module ──
export type AdminStudentStatus = 'verified' | 'pending' | 'needs_info' | 'prospective';

export interface AdminStudentStats {
  total: number;
  verified: number;
  pending: number;
  needsInfo: number;
  inactive: number;
  mentors: number;
  connections: number;
  pendingRequests: number;
  openReports: number;
  chatThreads: number | null;
  pendingMentors: number;
  chatEnabled: boolean;
  topCountries: { name: string; count: number }[];
  studyLevels: { name: string; count: number }[];
}

export interface AdminStudentRow extends StudentProfile {
  status: AdminStudentStatus;
  displayName: string | null;
  userName: string | null;
  email: string | null;
  avatar: string | null;
  universityName: string | null;
  countryName: string | null;
}

export interface AdminStudentDetail extends AdminStudentRow {
  previousCountryName: string | null;
  regionName: string | null;
  cityName: string | null;
  connectionsCount: number;
  reportsReceivedCount: number;
  reportsFiledCount: number;
}

export type StudentReportStatus = 'open' | 'reviewed' | 'dismissed';

export interface AdminStudentReport {
  id: string;
  reason: StudentReportReason;
  status: StudentReportStatus;
  createdAt: string;
  resolvedAt: string | null;
  resolvedByName: string | null;
  adminNote: string | null;
  messageId: string | null;
  messageThreadId: string | null;
  messagePreview: string | null;
  reporter: { id: string; displayName: string | null; userName: string | null; avatar: string | null };
  target: {
    id: string; displayName: string | null; userName: string | null; avatar: string | null;
    firstName: string | null; isActive: boolean | null;
  };
}

export interface AdminUniversity {
  id: number;
  name: string;
  countryId: number;
  countryName: string | null;
  regionId: number | null;
  regionName: string | null;
  cityId: number | null;
  cityName: string | null;
  studentCount: number;
  courseCount: number;
}

export interface AdminUniversityCourse {
  id: number;
  courseId: number;
  courseName: string;
  studyLevel: StudyLevel | null;
}

export interface AdminCourse {
  id: number;
  name: string;
  studentCount: number;
}
