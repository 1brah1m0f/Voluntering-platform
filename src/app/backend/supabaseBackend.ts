import { safeReturnPath } from '../../lib/navigation';
import { FunctionsHttpError, type AuthError, type PostgrestError, type SupabaseClient } from '@supabase/supabase-js';
import { FreeLimitError, type AcceptanceRequest, type Note, type Opportunity, type Peer, type Profile, type SavedItem, type SavedLetter, type SavedScholarship, type SavedSearch, type Scholarship, type ShortlistItem, type University, type UserRow } from '../types';
import { BackendError, type Backend } from './types';

const PROFILE_COLS = 'id, email, full_name, interests, country, plan, account_type, is_admin, digest_opt_out, reminders_opt_out, about, avatar_url, headline, roadmap, student_prefs, prefs';
// Used if supabase/app.sql hasn't been re-run yet and the newer columns are missing.
const PROFILE_COLS_BASE = 'id, email, full_name, interests, country, plan, is_admin';
const UNDEFINED_COLUMN = '42703';
const NOTE_COLS = 'id, body, color, pinned, created_at, updated_at';

function authError(e: AuthError): BackendError {
  const code = (e as AuthError & { code?: string }).code ?? '';
  const msg = e.message.toLowerCase();
  if (code === 'invalid_credentials' || msg.includes('invalid login')) return new BackendError('invalid_credentials', e.message);
  if (code === 'user_already_exists' || msg.includes('already registered')) return new BackendError('email_taken', e.message);
  if (code === 'weak_password' || msg.includes('password should')) return new BackendError('weak_password', e.message);
  if (code === 'email_not_confirmed' || msg.includes('not confirmed')) return new BackendError('email_not_confirmed', e.message);
  return new BackendError('unknown', e.message);
}

function dbError(e: PostgrestError): Error {
  if (e.message.includes('FREE_LIMIT_REACHED')) return new FreeLimitError();
  if (e.message.includes('NOTES_LIMIT')) return new BackendError('notes_limit', e.message);
  if (e.code === '42501') return new BackendError('not_allowed', e.message); // RLS / privilege
  return new BackendError('unknown', e.message);
}

export function createSupabaseBackend(sb: SupabaseClient): Backend {
  const uid = async () => (await sb.auth.getSession()).data.session?.user.id ?? null;

  return {
    async listCommunity(query = {}) {
      const { data, error } = await sb.rpc('search_community', {
        search_text: query.search ?? '', profile_kind: query.kind ?? null,
        relation: query.relation ?? null, person_id: query.personId ?? null, page_offset: query.offset ?? 0,
      });
      if (error) throw dbError(error);
      return data ?? [];
    },
    async getSocialProfile(id) {
      const { data, error } = await sb.from('community_profiles').select('*').eq('id', id).maybeSingle();
      if (error) throw dbError(error);
      return data;
    },
    async publishSocialProfile(input) {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      const { error } = await sb.from('social_profiles').upsert({ ...input, id, display_name: input.display_name.trim() });
      if (error) throw dbError(error);
    },
    async deleteSocialProfile() {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      const { error } = await sb.from('social_profiles').delete().eq('id', id);
      if (error) throw dbError(error);
    },
    async setFollowing(id, following) {
      const follower = await uid();
      if (!follower || follower === id) throw new BackendError('not_allowed');
      const table = sb.from('profile_follows');
      const { error } = following
        ? await table.upsert({ follower_id: follower, following_id: id }, { onConflict: 'follower_id,following_id', ignoreDuplicates: true })
        : await table.delete().eq('follower_id', follower).eq('following_id', id);
      if (error) throw dbError(error);
    },
    async listQuestions(scope) {
      const { data, error } = await sb.from('discussion_questions')
        .select('id, scope, author_name, title, body, created_at, answers:discussion_answers(id, question_id, author_name, body, created_at), stars:discussion_stars(user_id)')
        .eq('scope', scope).order('created_at', { ascending: false });
      if (error) throw dbError(error);
      const userId = await uid();
      return (data ?? []).map(q => ({ ...q,
        answers: q.answers.sort((a, b) => a.created_at.localeCompare(b.created_at)),
        stars: q.stars.length, starred: q.stars.some(s => s.user_id === userId),
      }));
    },
    async askQuestion(scope, title, body) {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const { error } = await sb.from('discussion_questions').insert({ scope, title: title.trim(), body: body.trim(), user_id: userId });
      if (error) throw dbError(error);
    },
    async answerQuestion(questionId, body) {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const { error } = await sb.from('discussion_answers').insert({ question_id: questionId, body: body.trim(), user_id: userId });
      if (error) throw dbError(error);
    },
    async starQuestion(questionId, starred) {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const query = sb.from('discussion_stars');
      const { error } = starred
        ? await query.upsert({ question_id: questionId, user_id: userId }, { onConflict: 'question_id,user_id', ignoreDuplicates: true })
        : await query.delete().eq('question_id', questionId).eq('user_id', userId);
      if (error) throw dbError(error);
    },
    async listHackathons() {
      const { data, error } = await sb.from('hackathons').select('*').order('deadline');
      if (error) throw dbError(error);
      return data ?? [];
    },
    async getHackathon(id) {
      const { data, error } = await sb.from('hackathons').select('*').eq('id', id).maybeSingle();
      if (error) throw dbError(error);
      return data;
    },
    async createHackathon(input) {
      const { data, error } = await sb.from('hackathons').insert(input).select('*').single();
      if (error) throw dbError(error);
      return data;
    },
    async updateHackathon(id, input) {
      const { data, error } = await sb.from('hackathons').update(input).eq('id', id).select('*').single();
      if (error) throw dbError(error);
      return data;
    },
    async deleteHackathon(id) {
      const { error } = await sb.from('hackathons').delete().eq('id', id);
      if (error) throw dbError(error);
    },
    async listHackathonEntries() {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const { data, error } = await sb.from('hackathon_entries').select('hackathon_id, stage').eq('user_id', userId);
      if (error) throw dbError(error);
      return data ?? [];
    },
    async setHackathonStage(id, stage) {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const query = sb.from('hackathon_entries');
      const { error } = stage === null
        ? await query.delete().eq('hackathon_id', id).eq('user_id', userId)
        : await query.upsert({ user_id: userId, hackathon_id: id, stage }, { onConflict: 'user_id,hackathon_id' });
      if (error) throw dbError(error);
    },
    mode: 'supabase',
    async listPlanNotifications() {
      const userId = await uid();
      if (!userId) return [];
      const { data, error } = await sb.from('plan_notifications').select('id, plan, created_at')
        .eq('user_id', userId).is('read_at', null).order('created_at', { ascending: false });
      if (error) throw dbError(error);
      return data ?? [];
    },
    async dismissPlanNotification(id) {
      const userId = await uid();
      if (!userId) throw new BackendError('not_allowed');
      const { error } = await sb.from('plan_notifications').update({ read_at: new Date().toISOString() })
        .eq('id', id).eq('user_id', userId);
      if (error) throw dbError(error);
    },
    supportsGoogle: true,

    getUserId: uid,

    onAuthChange(cb) {
      const { data } = sb.auth.onAuthStateChange((_event, session) => cb(session?.user.id ?? null));
      return () => data.subscription.unsubscribe();
    },

    async signUp(email, password, fullName, accountType) {
      const { data, error } = await sb.auth.signUp({
        email,
        password,
        // The sign-up trigger (handle_new_user) reads account_type from the metadata.
        options: {
          data: { full_name: fullName, account_type: accountType },
          emailRedirectTo: `${window.location.origin}${accountType === 'student' ? '/student' : '/app'}`,
        },
      });
      if (error) throw authError(error);
      // Supabase returns a user with no identities when the email is already registered.
      if (data.user && data.user.identities?.length === 0) throw new BackendError('email_taken');
      return data.session ? 'signed_in' : 'confirm_email';
    },

    async signIn(email, password) {
      const { error } = await sb.auth.signInWithPassword({ email, password });
      if (error) throw authError(error);
    },

    async signInWithGoogle(nextPath) {
      const { error } = await sb.auth.signInWithOAuth({
        provider: 'google',
        options: { redirectTo: `${window.location.origin}${safeReturnPath(nextPath)}` },
      });
      if (error) throw authError(error);
    },

    async claimStudentAccount() {
      const { data, error } = await sb.rpc('claim_student_account');
      if (error) throw dbError(error);
      return data === true;
    },

    async requestPasswordReset(email) {
      const { error } = await sb.auth.resetPasswordForEmail(email, { redirectTo: `${window.location.origin}/reset-password` });
      if (error) throw authError(error);
    },

    async updatePassword(password) {
      const { error } = await sb.auth.updateUser({ password });
      if (error) throw authError(error);
    },

    async signOut() {
      await sb.auth.signOut();
    },

    async getProfile() {
      const id = await uid();
      if (!id) return null;
      const { data, error } = await sb.from('profiles').select(PROFILE_COLS).eq('id', id).maybeSingle();
      if (error?.code === UNDEFINED_COLUMN) {
        console.warn('[profile] profile columns missing — re-run supabase/app.sql');
        const base = await sb.from('profiles').select(PROFILE_COLS_BASE).eq('id', id).maybeSingle();
        if (base.error) throw dbError(base.error);
        return base.data ? ({ ...base.data, account_type: 'regular', digest_opt_out: false, reminders_opt_out: false, about: '', avatar_url: '', headline: '', roadmap: [], student_prefs: {}, prefs: {} } as Profile) : null;
      }
      if (error) throw dbError(error);
      return data as Profile | null;
    },

    async updateProfile(patch) {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      const { data, error } = await sb.from('profiles').update(patch).eq('id', id).select(PROFILE_COLS).single();
      if (error) throw dbError(error);
      return data as Profile;
    },

    async setAvatar(image) {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      const bucket = sb.storage.from('avatars');
      const { data: old } = await sb.from('profiles').select('avatar_url').eq('id', id).single();
      let avatar_url = '';
      if (image) {
        // A new file name each time, so browsers and the CDN never show a cached old photo.
        const path = `${id}/${Date.now()}.jpg`;
        const { error } = await bucket.upload(path, image, { contentType: 'image/jpeg' });
        if (error) throw new BackendError('unknown', error.message);
        avatar_url = bucket.getPublicUrl(path).data.publicUrl;
      }
      const { data, error } = await sb.from('profiles').update({ avatar_url }).eq('id', id).select(PROFILE_COLS).single();
      if (error) throw dbError(error);
      // Clean up the previous upload (a Google picture URL isn't ours to delete).
      const marker = '/storage/v1/object/public/avatars/';
      const oldUrl = (old?.avatar_url as string | undefined) ?? '';
      if (oldUrl.includes(marker)) await bucket.remove([oldUrl.split(marker)[1]]);
      return data as Profile;
    },

    async cancelPremium() {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      const { error } = await sb.rpc('cancel_premium');
      if (error) throw dbError(error);
      const { data, error: readError } = await sb.from('profiles').select(PROFILE_COLS).eq('id', id).single();
      if (readError) throw dbError(readError);
      return data as Profile;
    },

    async listOpportunities() {
      const { data, error } = await sb.from('opportunities').select('*').order('deadline', { ascending: true });
      if (error) throw dbError(error);
      return data as Opportunity[];
    },

    async getOpportunity(id) {
      const { data, error } = await sb.from('opportunities').select('*').eq('id', id).maybeSingle();
      if (error) throw dbError(error);
      return data as Opportunity | null;
    },

    async createOpportunity(input) {
      const { data, error } = await sb.from('opportunities').insert(input).select('*').single();
      if (error) throw dbError(error);
      return data as Opportunity;
    },

    async updateOpportunity(id, input) {
      const { data, error } = await sb.from('opportunities').update(input).eq('id', id).select('*').single();
      if (error) throw dbError(error);
      return data as Opportunity;
    },

    async deleteOpportunity(id) {
      const { error } = await sb.from('opportunities').delete().eq('id', id);
      if (error) throw dbError(error);
    },

    async premiumEarlyCount() {
      const { data, error } = await sb.rpc('premium_early_count');
      if (error) return 0; // function missing until app.sql is re-run — just hide the teaser
      return typeof data === 'number' ? data : 0;
    },

    async listUsers() {
      const { data, error } = await sb.from('profiles').select(`${PROFILE_COLS}, created_at`).order('created_at', { ascending: false });
      if (error) throw dbError(error);
      return data as UserRow[];
    },

    async listAcceptanceRequests() {
      const { data, error } = await sb.rpc('list_acceptance_requests');
      if (error) throw dbError(error);
      return (data ?? []) as AcceptanceRequest[];
    },

    async setAcceptanceVerified(userId, opportunityId, verified) {
      const { error } = await sb.rpc('set_acceptance_verified', { target_user: userId, target_opp: opportunityId, verified });
      if (error) throw dbError(error);
    },

    async setUserPlan(userId, plan) {
      const { error } = await sb.rpc('set_user_plan', { target: userId, new_plan: plan });
      if (error) throw dbError(error);
    },

    async setAccountType(userId, type) {
      const { error } = await sb.rpc('set_account_type', { target: userId, new_type: type });
      if (error) throw dbError(error);
    },

    async ai(request) {
      const { data, error } = await sb.functions.invoke('ai', { body: request });
      if (error) {
        let code = '';
        let detail: string | undefined; // only sent to admins, for debugging setup problems
        if (error instanceof FunctionsHttpError) {
          try {
            ({ error: code = '', detail } = (await error.context.json()) as { error?: string; detail?: string });
          } catch {
            /* non-JSON error body */
          }
        }
        // The live function predates this action (supabase/functions/ai needs a redeploy).
        if (code === 'bad_request' && detail === 'bad action') {
          console.warn('[ai] this action is missing on the server — redeploy supabase/functions/ai');
          throw new BackendError('not_configured');
        }
        if (code === 'premium_required' || code === 'student_required' || code === 'daily_limit' || code === 'question_limit' || code === 'rate_limited' || code === 'refused' || code === 'not_configured') throw new BackendError(code, detail);
        throw new BackendError('ai_unavailable', detail);
      }
      return data as { result: unknown; remaining: number };
    },

    async deleteAccount() {
      const { error } = await sb.functions.invoke('account', { body: { action: 'delete', confirm: true } });
      if (error) {
        const body = error instanceof FunctionsHttpError ? ((await error.context.json().catch(() => null)) as { error?: string } | null) : null;
        throw new BackendError(body?.error === 'admin_account' ? 'not_allowed' : 'unknown', body?.error);
      }
      // The account is gone on the server; this only clears the session kept in the browser.
      await sb.auth.signOut({ scope: 'local' });
    },

    async aiStatus() {
      // Fails (and so reports "not ready") while the function isn't deployed yet.
      const { data, error } = await sb.functions.invoke('ai', { body: { action: 'status' } });
      const d = (error ? null : data) as { configured?: boolean; limit?: number; remaining?: number } | null;
      return { configured: d?.configured === true, limit: d?.limit ?? null, remaining: d?.remaining ?? null };
    },

    async listSaved() {
      const { data, error } = await sb.from('saved_opportunities').select('opportunity_id, status, created_at, updated_at, share_contact, checklist, note');
      if (error?.code === UNDEFINED_COLUMN) {
        // supabase/app.sql not re-run yet: no sharing / prep columns.
        const base = await sb.from('saved_opportunities').select('opportunity_id, status, created_at, updated_at');
        if (base.error) throw dbError(base.error);
        return base.data as SavedItem[];
      }
      if (error) throw dbError(error);
      return data as SavedItem[];
    },

    async save(opportunityId) {
      const { data, error } = await sb.from('saved_opportunities').insert({ opportunity_id: opportunityId }).select('opportunity_id, status, created_at, updated_at').single();
      if (error) throw dbError(error);
      return data as SavedItem;
    },

    async setStatus(opportunityId, status) {
      const { error } = await sb.from('saved_opportunities').update({ status }).eq('opportunity_id', opportunityId);
      if (error) throw dbError(error);
    },

    async unsave(opportunityId) {
      const { error } = await sb.from('saved_opportunities').delete().eq('opportunity_id', opportunityId);
      if (error) throw dbError(error);
    },

    async updateTracking(opportunityId, patch) {
      const { error } = await sb.from('saved_opportunities').update(patch).eq('opportunity_id', opportunityId);
      if (error) throw dbError(error);
    },

    async setShareContact(opportunityId, share) {
      const { error } = await sb.from('saved_opportunities').update({ share_contact: share }).eq('opportunity_id', opportunityId);
      if (error) throw dbError(error);
    },

    async acceptedPeers(opportunityId) {
      const { data, error } = await sb.rpc('accepted_peers', { opp: opportunityId });
      if (error) throw dbError(error);
      return (data ?? []) as Peer[];
    },

    async studentCounts() {
      const { data, error } = await sb.rpc('student_catalog_counts');
      if (error) throw dbError(error);
      return data as { scholarships: number; universities: number };
    },

    async listScholarships() {
      const { data, error } = await sb.from('scholarships').select('*').order('sort');
      if (error) throw dbError(error);
      return data as Scholarship[];
    },

    async listUniversities() {
      const { data, error } = await sb.from('universities').select('*').order('sort');
      if (error) throw dbError(error);
      return data as University[];
    },

    async listShortlist() {
      const { data, error } = await sb.from('student_shortlist').select('university_id, status');
      if (error) throw dbError(error);
      return data as ShortlistItem[];
    },

    async addToShortlist(universityId) {
      const { error } = await sb.from('student_shortlist').upsert({ university_id: universityId }, { onConflict: 'user_id,university_id', ignoreDuplicates: true });
      if (error) throw dbError(error);
    },

    async setShortlistStatus(universityId, status) {
      const { error } = await sb.from('student_shortlist').update({ status }).eq('university_id', universityId);
      if (error) throw dbError(error);
    },

    async removeFromShortlist(universityId) {
      const { error } = await sb.from('student_shortlist').delete().eq('university_id', universityId);
      if (error) throw dbError(error);
    },

    async listSavedScholarships() {
      const { data, error } = await sb.from('student_saved_scholarships').select('scholarship_id, status');
      if (error) throw dbError(error);
      return data as SavedScholarship[];
    },

    async saveScholarship(scholarshipId) {
      const { error } = await sb
        .from('student_saved_scholarships')
        .upsert({ scholarship_id: scholarshipId }, { onConflict: 'user_id,scholarship_id', ignoreDuplicates: true });
      if (error) throw dbError(error);
    },

    async setScholarshipStatus(scholarshipId, status) {
      const { error } = await sb.from('student_saved_scholarships').update({ status }).eq('scholarship_id', scholarshipId);
      if (error) throw dbError(error);
    },

    async unsaveScholarship(scholarshipId) {
      const { error } = await sb.from('student_saved_scholarships').delete().eq('scholarship_id', scholarshipId);
      if (error) throw dbError(error);
    },

    async listSearches() {
      const { data, error } = await sb.from('saved_searches').select('id, name, params, last_seen_at, created_at').order('created_at');
      if (error) throw dbError(error);
      return data as SavedSearch[];
    },

    async saveSearch(name, params) {
      const { data, error } = await sb.from('saved_searches').insert({ name, params }).select('id, name, params, last_seen_at, created_at').single();
      if (error) throw dbError(error);
      return data as SavedSearch;
    },

    async markSearchSeen(id) {
      const { error } = await sb.from('saved_searches').update({ last_seen_at: new Date().toISOString() }).eq('id', id);
      if (error) throw dbError(error);
    },

    async deleteSearch(id) {
      const { error } = await sb.from('saved_searches').delete().eq('id', id);
      if (error) throw dbError(error);
    },

    async listNotes() {
      const { data, error } = await sb.from('notes').select(NOTE_COLS).order('pinned', { ascending: false }).order('updated_at', { ascending: false });
      if (error) throw dbError(error);
      return data as Note[];
    },

    async addNote(body, color) {
      const { data, error } = await sb.from('notes').insert({ body, color }).select(NOTE_COLS).single();
      if (error) throw dbError(error);
      return data as Note;
    },

    async updateNote(id, patch) {
      const { data, error } = await sb.from('notes').update(patch).eq('id', id).select(NOTE_COLS).single();
      if (error) throw dbError(error);
      return data as Note;
    },

    async deleteNote(id) {
      const { error } = await sb.from('notes').delete().eq('id', id);
      if (error) throw dbError(error);
    },

    async getLetter(opportunityId) {
      const { data, error } = await sb.from('letters').select('content, updated_at').eq('opportunity_id', opportunityId).maybeSingle();
      if (error) throw dbError(error);
      return data as SavedLetter | null;
    },

    async saveLetter(opportunityId, content) {
      const id = await uid();
      if (!id) throw new BackendError('not_allowed');
      // Update first, then insert: an upsert would need permission to change every column it names,
      // and users may only change `content` (supabase/app.sql). A trigger sets updated_at.
      const cols = 'content, updated_at';
      const updated = await sb.from('letters').update({ content }).eq('opportunity_id', opportunityId).select(cols).maybeSingle();
      if (updated.error) throw dbError(updated.error);
      if (updated.data) return updated.data as SavedLetter;
      const { data, error } = await sb.from('letters').insert({ opportunity_id: opportunityId, content }).select(cols).single();
      if (error) throw dbError(error);
      return data as SavedLetter;
    },
  };
}
