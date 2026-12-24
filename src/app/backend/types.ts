import type { SocialProfile, SocialProfileInput, CommunityQuery } from '../types';
import type { Hackathon, HackathonInput, HackathonEntry, HackathonStage } from '../hackathons/types';
import type { AcceptanceRequest, AccountType, AiRequest, Note, NoteColor, Opportunity, OpportunityInput, Peer, Plan, Profile, SavedItem, SavedLetter, SavedScholarship, SavedSearch, Scholarship, ShortlistItem, ShortlistStatus, SignUpResult, University, Status, UserRow } from '../types';

export interface PlanNotification { id: string; plan: 'premium' | 'student'; created_at: string }

export type ProfilePatch = Partial<Pick<Profile, 'full_name' | 'interests' | 'country' | 'digest_opt_out' | 'reminders_opt_out' | 'about' | 'headline' | 'roadmap' | 'student_prefs' | 'prefs'>>;

/**
 * Error codes surfaced to the UI. Implementations throw `BackendError` with one
 * of these so pages can show a translated message.
 */
export type ErrorCode =
  | 'invalid_credentials'
  | 'email_taken'
  | 'weak_password'
  | 'email_not_confirmed'
  | 'not_allowed'
  | 'unknown'
  // AI assistant
  | 'premium_required'
  | 'student_required'
  | 'daily_limit'
  | 'question_limit'
  | 'rate_limited'
  | 'ai_unavailable'
  | 'not_configured'
  | 'refused'
  | 'notes_limit';

export class BackendError extends Error {
  constructor(
    public code: ErrorCode,
    message?: string,
  ) {
    super(message ?? code);
  }
}

export interface DiscussionAnswer {
  id: string;
  question_id: string;
  author_name: string;
  body: string;
  created_at: string;
}
export interface DiscussionQuestion {
  id: string;
  scope: string;
  author_name: string;
  title: string;
  body: string;
  created_at: string;
  answers: DiscussionAnswer[];
  stars: number;
  starred: boolean;
}

export interface Backend {
  listCommunity(query?: CommunityQuery): Promise<SocialProfile[]>;
  getSocialProfile(id: string): Promise<SocialProfile | null>;
  publishSocialProfile(input: SocialProfileInput): Promise<void>;
  deleteSocialProfile(): Promise<void>;
  setFollowing(id: string, following: boolean): Promise<void>;

  /** Admin-only hackathon preview. Enforced by database RLS as well. */
  listHackathons(): Promise<Hackathon[]>;
  getHackathon(id: string): Promise<Hackathon | null>;
  createHackathon(input: HackathonInput): Promise<Hackathon>;
  updateHackathon(id: string, input: HackathonInput): Promise<Hackathon>;
  deleteHackathon(id: string): Promise<void>;
  listHackathonEntries(): Promise<HackathonEntry[]>;
  setHackathonStage(id: string, stage: HackathonStage | null): Promise<void>;

  listQuestions(scope: string): Promise<DiscussionQuestion[]>;
  askQuestion(scope: string, title: string, body: string): Promise<void>;
  answerQuestion(questionId: string, body: string): Promise<void>;
  starQuestion(questionId: string, starred: boolean): Promise<void>;
  mode: 'supabase' | 'demo';
  /** Whether "Continue with Google" can be offered. */
  supportsGoogle: boolean;

  getUserId(): Promise<string | null>;
  onAuthChange(cb: (userId: string | null) => void): () => void;
  signUp(email: string, password: string, fullName: string, accountType: AccountType): Promise<SignUpResult>;
  signIn(email: string, password: string): Promise<void>;
  /** Redirects to Google; the browser comes back to `nextPath` signed in. */
  signInWithGoogle(nextPath: string): Promise<void>;
  /** After Google sign-up on the Student tab: makes the brand-new account a student account. False if it isn't new. */
  claimStudentAccount(): Promise<boolean>;
  signOut(): Promise<void>;
  /** Deletes the signed-in person's account and everything in it, for good. `not_allowed` for admins. */
  deleteAccount(): Promise<void>;
  /** Emails a link to /reset-password. Resolves even if the address is unknown. */
  requestPasswordReset(email: string): Promise<void>;
  /** Sets a new password for the signed-in user (also used after a reset link). */
  updatePassword(password: string): Promise<void>;

  listPlanNotifications(): Promise<PlanNotification[]>;
  dismissPlanNotification(id: string): Promise<void>;

  getProfile(): Promise<Profile | null>;
  updateProfile(patch: ProfilePatch): Promise<Profile>;
  /** Uploads a (already resized) profile photo, or removes it with `null`. */
  setAvatar(image: Blob | null): Promise<Profile>;
  /** Premium user switches themselves back to the free plan. */
  cancelPremium(): Promise<Profile>;

  /** Published opportunities (admins also get drafts). */
  listOpportunities(): Promise<Opportunity[]>;
  getOpportunity(id: string): Promise<Opportunity | null>;
  createOpportunity(input: OpportunityInput): Promise<Opportunity>;
  updateOpportunity(id: string, input: OpportunityInput): Promise<Opportunity>;
  deleteOpportunity(id: string): Promise<void>;

  /** Opportunities still in the Premium-only window (for the free-plan teaser). */
  premiumEarlyCount(): Promise<number>;

  /** Admin only. */
  listUsers(): Promise<UserRow[]>;
  listAcceptanceRequests(): Promise<AcceptanceRequest[]>;
  setAcceptanceVerified(userId: string, opportunityId: string, verified: boolean): Promise<void>;
  setUserPlan(userId: string, plan: Plan): Promise<void>;
  /** Also resets a plan the new type doesn't have (premium ↔ student) to basic. */
  setAccountType(userId: string, type: AccountType): Promise<void>;

  /** Free AI assistant; `result` shape depends on the action (see AiQuestions/AiDraft/AiReview). */
  ai(request: AiRequest): Promise<{ result: unknown; remaining: number }>;
  /**
   * Whether the AI assistant is deployed with an API key (false until it's set up),
   * and the signed-in user's uses per day and what's left today (null if unknown).
   */
  aiStatus(): Promise<{ configured: boolean; limit: number | null; remaining: number | null }>;

  /** Student section. Catalogue reads fail (RLS) unless the user is on the Student plan. */
  studentCounts(): Promise<{ scholarships: number; universities: number }>;
  listScholarships(): Promise<Scholarship[]>;
  listUniversities(): Promise<University[]>;
  listShortlist(): Promise<ShortlistItem[]>;
  addToShortlist(universityId: string): Promise<void>;
  setShortlistStatus(universityId: string, status: ShortlistStatus): Promise<void>;
  removeFromShortlist(universityId: string): Promise<void>;
  listSavedScholarships(): Promise<SavedScholarship[]>;
  saveScholarship(scholarshipId: string): Promise<void>;
  setScholarshipStatus(scholarshipId: string, status: ShortlistStatus): Promise<void>;
  unsaveScholarship(scholarshipId: string): Promise<void>;

  /** Saved searches (max 10). */
  listSearches(): Promise<SavedSearch[]>;
  saveSearch(name: string, params: string): Promise<SavedSearch>;
  /** Marks a search as opened now, so its "new" count resets. */
  markSearchSeen(id: string): Promise<void>;
  deleteSearch(id: string): Promise<void>;

  /** Private notes, pinned first then newest. Max 100 (NOTES_LIMIT). */
  listNotes(): Promise<Note[]>;
  addNote(body: string, color: NoteColor): Promise<Note>;
  updateNote(id: string, patch: Partial<Pick<Note, 'body' | 'color' | 'pinned'>>): Promise<Note>;
  deleteNote(id: string): Promise<void>;

  /** The user's saved motivation letter for an opportunity, if any. */
  getLetter(opportunityId: string): Promise<SavedLetter | null>;
  saveLetter(opportunityId: string, content: string): Promise<SavedLetter>;

  /** Application prep for a tracked opportunity: checklist and private note. */
  updateTracking(opportunityId: string, patch: { checklist?: string[]; note?: string }): Promise<void>;
  /** Opt in/out of sharing contact details with others accepted to the same opportunity. */
  setShareContact(opportunityId: string, share: boolean): Promise<void>;
  /** Others accepted to the opportunity who share (empty unless the caller is accepted and sharing). */
  acceptedPeers(opportunityId: string): Promise<Peer[]>;

  listSaved(): Promise<SavedItem[]>;
  /** Throws FreeLimitError when a free-plan user is at the limit. */
  save(opportunityId: string): Promise<SavedItem>;
  setStatus(opportunityId: string, status: Status): Promise<void>;
  unsave(opportunityId: string): Promise<void>;
}
