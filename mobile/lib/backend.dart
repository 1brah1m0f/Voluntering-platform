import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'model.dart';

/// An error with a text for the person using the app.
class AppError implements Exception {
  const AppError(this.message);
  final String message;
  @override
  String toString() => message;
}

const offlineMessage = 'İnternet bağlantısı yoxdur. Bir az sonra yenidən cəhd et.';
const _unknownMessage = 'Nəsə alınmadı. Bir az sonra yenidən cəhd et.';

/// The database and the accounts, the same ones as the site's.
abstract class Backend {
  /// Null while signed out.
  String? get userId;
  String get email;
  String get fullName;

  /// Sends an event after every sign-in and sign-out, and an [AppError] when signing in with Google
  /// could not be finished.
  Stream<void> get authChanges;

  /// Rows as they are in the database, so they can be kept for offline use.
  Future<List<Map<String, dynamic>>> opportunities();

  Future<Map<String, SavedEntry>> savedEntries();
  Future<void> save(String id);
  Future<void> remove(String id);
  Future<void> update(String id, SavedEntry entry);

  Future<void> signIn(String email, String password);

  /// False when the address has to be confirmed by e-mail first.
  Future<bool> signUp(String fullName, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
}

class SupabaseBackend implements Backend {
  SupabaseBackend(this._sb);
  final SupabaseClient _sb;

  static Future<SupabaseBackend> start() async {
    final supabase = await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    return SupabaseBackend(supabase.client);
  }

  User? get _user => _sb.auth.currentUser;

  @override
  String? get userId => _user?.id;
  @override
  String get email => _user?.email ?? '';
  @override
  String get fullName => switch (_user?.userMetadata?['full_name']) {
    final String name => name.trim(),
    _ => '',
  };

  @override
  Stream<void> get authChanges => _sb.auth.onAuthStateChange.transform(
    StreamTransformer.fromHandlers(
      handleError: (error, _, sink) {
        // No connection while renewing the session: the next call says so by itself.
        if (error is AuthRetryableFetchException) return;
        sink.addError(const AppError('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'));
      },
    ),
  );

  @override
  Future<List<Map<String, dynamic>>> opportunities() =>
      _run(() => _sb.from('opportunities').select().eq('published', true).order('deadline', ascending: true));

  @override
  Future<Map<String, SavedEntry>> savedEntries() => _run(() async {
    final rows = await _sb.from('saved_opportunities').select('opportunity_id, status, note');
    return {for (final row in rows) row['opportunity_id'] as String: SavedEntry.fromJson(row)};
  });

  @override
  Future<void> save(String id) => _run(() async {
    try {
      await _sb.from('saved_opportunities').insert({'opportunity_id': id});
    } on PostgrestException catch (e) {
      // Already on the list, saved on the site in the meantime.
      if (e.code != '23505') rethrow;
    }
  });

  @override
  Future<void> remove(String id) => _run(() => _sb.from('saved_opportunities').delete().eq('opportunity_id', id));

  @override
  Future<void> update(String id, SavedEntry entry) =>
      _run(() => _sb.from('saved_opportunities').update(entry.toJson()).eq('opportunity_id', id));

  @override
  Future<void> signIn(String email, String password) =>
      _run(() => _sb.auth.signInWithPassword(email: email, password: password));

  @override
  Future<bool> signUp(String fullName, String email, String password) => _run(() async {
    final result = await _sb.auth.signUp(
      email: email,
      password: password,
      // The sign-up trigger (handle_new_user) reads both.
      data: {'full_name': fullName, 'account_type': 'regular'},
      emailRedirectTo: '$siteUrl/app',
    );
    // Supabase answers with a user without identities when the address is already registered.
    if (result.user?.identities?.isEmpty ?? false) throw const AppError(_emailTaken);
    return result.session != null;
  });

  @override
  Future<void> signInWithGoogle() => _run(
    () => _sb.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: loginPage,
      authScreenLaunchMode: LaunchMode.externalApplication,
    ),
  );

  // Sent without the client: it would tie the link to this app, and the new password is chosen on the site.
  @override
  Future<void> sendPasswordReset(String email) => _run(() async {
    final reply = await http.post(
      Uri.parse('$supabaseUrl/auth/v1/recover').replace(queryParameters: {'redirect_to': '$siteUrl/reset-password'}),
      headers: {'apikey': supabaseKey, 'content-type': 'application/json'},
      body: jsonEncode({'email': email}),
    );
    if (reply.statusCode == 429) throw const AppError(_tooMany);
    if (reply.statusCode >= 400) throw const AppError(_unknownMessage);
  });

  @override
  Future<void> signOut() => _run(() => _sb.auth.signOut());
}

const _emailTaken = 'Bu e-poçtla artıq hesab var. Daxil olmağa çalış.';
const _tooMany = 'Çox cəhd etdin. Bir neçə dəqiqə sonra yenidən yoxla.';

/// Runs a call and turns its errors into texts.
Future<T> _run<T>(Future<T> Function() call) async {
  try {
    return await call().timeout(const Duration(seconds: 20));
  } on AppError {
    rethrow;
  } on AuthRetryableFetchException {
    throw const AppError(offlineMessage);
  } on AuthException catch (e) {
    throw AppError(switch (e.code) {
      'invalid_credentials' => 'E-poçt və ya şifrə yanlışdır.',
      'user_already_exists' || 'email_exists' => _emailTaken,
      'weak_password' => 'Şifrə çox zəifdir. Daha uzun şifrə yaz.',
      'email_not_confirmed' => 'Əvvəlcə e-poçtuna gələn linklə hesabını təsdiqlə.',
      'over_request_rate_limit' || 'over_email_send_rate_limit' => _tooMany,
      _ => _unknownMessage,
    });
  } on PostgrestException {
    throw const AppError(_unknownMessage);
  } catch (_) {
    // What is left is the network: no connection, no DNS, a timeout.
    throw const AppError(offlineMessage);
  }
}
