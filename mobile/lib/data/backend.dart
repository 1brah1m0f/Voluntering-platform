import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'section.dart';

/// An error with a text for the person using the app.
class AppError implements Exception {
  const AppError(this.message, {this.offline = false, this.code = ''});
  final String message;

  /// The server's own name for the problem, when it gave one.
  final String code;

  /// The server was not reached: the same thing can work later.
  final bool offline;
  @override
  String toString() => message;
}

const offlineError = AppError('İnternet bağlantısı yoxdur. Bir az sonra yenidən cəhd et.', offline: true);
const _unknown = AppError('Nəsə alınmadı. Bir az sonra yenidən cəhd et.');

/// The database and the accounts, the same ones as the site's.
abstract class Backend {
  /// Null while signed out.
  String? get userId;
  String get email;

  /// Sends an event after every sign-in and sign-out, and an [AppError] when signing in with Google
  /// could not be finished.
  Stream<void> get authChanges;

  /// Rows as they are in the database.
  Future<List<Map<String, dynamic>>> rows(Section section);
  Future<void> send(Change change);

  Future<void> signIn(String email, String password);

  /// False when the address has to be confirmed by e-mail first.
  Future<bool> signUp(String fullName, String email, String password);
  Future<void> signInWithGoogle();

  Future<void> sendPasswordReset(String email);
  Future<void> changePassword(String password);
  Future<void> signOut();

  /// Deletes the account and everything in it, for good.
  Future<void> deleteAccount();

  /// Saves a JPEG as the profile photo, or removes the photo.
  Future<void> setPhoto(Uint8List? jpeg);

  /// The assistant on the server. The shape of the answer depends on `request['action']`.
  Future<Map<String, dynamic>> ai(Map<String, dynamic> request);

  Future<List<Map<String, dynamic>>> questions(String scope);
  Future<void> ask(String scope, String title, String body);
  Future<void> answer(String questionId, String body);
  Future<void> star(String questionId, bool on);

  /// Others accepted to the same opening who also share their contact.
  Future<List<Map<String, dynamic>>> peers(String opportunityId);

  /// 24 at a time. [relation]: followers or following of [personId].
  Future<List<Map<String, dynamic>>> community({String search = '', String? kind, String? relation, String? personId, int offset = 0});
  Future<Map<String, dynamic>?> member(String id);
  Future<void> follow(String id, bool on);
  Future<void> publishMember(Map<String, dynamic> values);
  Future<void> removeMember();
}

class SupabaseBackend implements Backend {
  SupabaseBackend(this._sb);
  final SupabaseClient _sb;

  static Future<SupabaseBackend> start() async {
    final supabase = await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    return SupabaseBackend(supabase.client);
  }

  String get _id => userId ?? (throw const AppError('Əvvəlcə hesabına daxil ol.'));

  @override
  String? get userId => _sb.auth.currentUser?.id;
  @override
  String get email => _sb.auth.currentUser?.email ?? '';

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
  Future<List<Map<String, dynamic>>> rows(Section s) => _run(() async {
    var query = _sb.from(s.table).select(s.columns);
    if (s == Section.opportunities) query = query.eq('published', true);
    if (s == Section.profile) query = query.eq('id', _id);
    final order = s.order;
    return order == null ? await query : await query.order(order, ascending: true);
  });

  @override
  Future<void> send(Change c) => _run(() async {
    final table = _sb.from(c.section.table);
    final key = c.section.key;
    switch (c.action) {
      case 'insert':
        await _insert(c);
      case 'update':
        await table.update(c.values).eq(key, c.id);
      case 'put':
        final changed = await table.update(c.values).eq(key, c.id).select(key);
        if (changed.isEmpty) await _insert(c);
      case 'delete':
        await table.delete().eq(key, c.id);
    }
  });

  Future<void> _insert(Change c) async {
    try {
      await _sb.from(c.section.table).insert({c.section.key: c.id, ...c.values});
    } on PostgrestException catch (e) {
      // Already there: added on the site, or sent before the connection broke.
      if (e.code != '23505') rethrow;
    }
  }

  @override
  Future<void> signIn(String email, String password) => _run(() => _sb.auth.signInWithPassword(email: email, password: password));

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
    if (result.user?.identities?.isEmpty ?? false) throw _emailTaken;
    return result.session != null;
  });

  @override
  Future<void> signInWithGoogle() =>
      _run(() => _sb.auth.signInWithOAuth(OAuthProvider.google, redirectTo: loginPage, authScreenLaunchMode: LaunchMode.externalApplication));

  // Sent without the client: it would tie the link to this app, and the new password is chosen on the site.
  @override
  Future<void> sendPasswordReset(String email) => _run(() async {
    final reply = await http.post(
      Uri.parse('$supabaseUrl/auth/v1/recover').replace(queryParameters: {'redirect_to': '$siteUrl/reset-password'}),
      headers: {'apikey': supabaseKey, 'content-type': 'application/json'},
      body: jsonEncode({'email': email}),
    );
    if (reply.statusCode == 429) throw _tooMany;
    if (reply.statusCode >= 400) throw _unknown;
  });

  @override
  Future<void> changePassword(String password) => _run(() => _sb.auth.updateUser(UserAttributes(password: password)));

  @override
  Future<void> signOut() => _run(() => _sb.auth.signOut());

  @override
  Future<void> deleteAccount() async {
    try {
      await _sb.functions.invoke('account', body: {'action': 'delete', 'confirm': true}).timeout(const Duration(seconds: 30));
    } on FunctionException catch (e) {
      throw switch (e.details) {
        {'error': 'admin_account'} => const AppError('Admin hesabı tətbiqdən silinmir. Əvvəlcə admin hüququnu başqasına ver.', code: 'admin_account'),
        _ => const AppError('Hesab silinmədi. Bir az sonra yenidən cəhd et və ya $contactEmail ünvanına yaz.', code: 'not_deleted'),
      };
    } catch (_) {
      throw offlineError;
    }
  }

  @override
  Future<void> setPhoto(Uint8List? jpeg) => _run(() async {
    final id = _id;
    final photos = _sb.storage.from('avatars');
    final before = await _sb.from('profiles').select('avatar_url').eq('id', id).single();
    var url = '';
    if (jpeg != null) {
      // A new name each time, so nobody is shown an old photo from a cache.
      final path = '$id/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await photos.uploadBinary(path, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg'));
      url = photos.getPublicUrl(path);
    }
    await _sb.from('profiles').update({'avatar_url': url}).eq('id', id);
    // A picture from Google isn't ours to delete.
    final old = '${before['avatar_url'] ?? ''}'.split('/storage/v1/object/public/avatars/');
    if (old.length == 2) await photos.remove([old.last]);
  });

  @override
  Future<Map<String, dynamic>> ai(Map<String, dynamic> request) async {
    try {
      final reply = await _sb.functions.invoke('ai', body: request).timeout(const Duration(seconds: 120));
      return (reply.data as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final code = switch (e.details) {
        {'error': final String code} => code,
        _ => '',
      };
      throw AppError(_aiErrors[code] ?? 'AI köməkçi hazırda əlçatan deyil. Bir az sonra yenidən cəhd et.', code: code.isEmpty ? 'unavailable' : code);
    } catch (_) {
      throw offlineError;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> questions(String scope) => _run(() async {
    final rows = await _sb
        .from('discussion_questions')
        .select('id, author_name, title, body, created_at, answers:discussion_answers(id, author_name, body, created_at), stars:discussion_stars(user_id)')
        .eq('scope', scope)
        .order('created_at', ascending: false);
    final me = userId;
    return [
      for (final q in rows)
        {
          ...q,
          'answers': [...q['answers'] as List]..sort((a, b) => ((a as Map)['created_at'] as String).compareTo((b as Map)['created_at'] as String)),
          'stars': (q['stars'] as List).length,
          'starred': (q['stars'] as List).any((s) => (s as Map)['user_id'] == me),
        },
    ];
  });

  @override
  Future<void> ask(String scope, String title, String body) =>
      _run(() => _sb.from('discussion_questions').insert({'scope': scope, 'title': title, 'body': body, 'user_id': _id}));

  @override
  Future<void> answer(String questionId, String body) =>
      _run(() => _sb.from('discussion_answers').insert({'question_id': questionId, 'body': body, 'user_id': _id}));

  @override
  Future<void> star(String questionId, bool on) => _run(() async {
    final stars = _sb.from('discussion_stars');
    if (on) {
      await stars.upsert({'question_id': questionId, 'user_id': _id}, onConflict: 'question_id,user_id', ignoreDuplicates: true);
    } else {
      await stars.delete().eq('question_id', questionId).eq('user_id', _id);
    }
  });

  @override
  Future<List<Map<String, dynamic>>> peers(String opportunityId) => _list('accepted_peers', {'opp': opportunityId});

  @override
  Future<List<Map<String, dynamic>>> community({String search = '', String? kind, String? relation, String? personId, int offset = 0}) =>
      _list('search_community', {'search_text': search, 'profile_kind': kind, 'relation': relation, 'person_id': personId, 'page_offset': offset});

  Future<List<Map<String, dynamic>>> _list(String function, Map<String, dynamic> params) =>
      _run(() async => ((await _sb.rpc<dynamic>(function, params: params)) as List? ?? const []).cast<Map<String, dynamic>>());

  @override
  Future<Map<String, dynamic>?> member(String id) => _run(() => _sb.from('community_profiles').select().eq('id', id).maybeSingle());

  @override
  Future<void> follow(String id, bool on) => _run(() async {
    final follows = _sb.from('profile_follows');
    if (on) {
      await follows.upsert({'follower_id': _id, 'following_id': id}, onConflict: 'follower_id,following_id', ignoreDuplicates: true);
    } else {
      await follows.delete().eq('follower_id', _id).eq('following_id', id);
    }
  });

  @override
  Future<void> publishMember(Map<String, dynamic> values) => _run(() => _sb.from('social_profiles').upsert({...values, 'id': _id}));

  @override
  Future<void> removeMember() => _run(() => _sb.from('social_profiles').delete().eq('id', _id));
}

const _emailTaken = AppError('Bu e-poçtla artıq hesab var. Daxil olmağa çalış.');
const _tooMany = AppError('Çox cəhd etdin. Bir neçə dəqiqə sonra yenidən yoxla.');
const _aiErrors = {
  'premium_required': 'AI köməkçi bu hesab üçün əlçatan deyil.',
  'question_limit': 'Bu gün sual yaratma limitinə çatdın. Sabah yenidən cəhd et.',
  'rate_limited': 'Çox tez sorğu göndərdin. Bir dəqiqə sonra yenidən cəhd et.',
  'daily_limit': 'Bu günkü 10 AI istifadə limitinə çatdın. Sabah yenidən cəhd et.',
  'refused': 'AI bu sorğunu emal edə bilmədi. Mətni dəyişib yenidən cəhd et.',
  'not_configured': 'AI köməkçi tezliklə aktiv olacaq.',
};

/// Runs a call and turns its errors into texts.
Future<T> _run<T>(Future<T> Function() call) async {
  try {
    return await call().timeout(const Duration(seconds: 20));
  } on AppError {
    rethrow;
  } on AuthRetryableFetchException {
    throw offlineError;
  } on AuthException catch (e) {
    throw switch (e.code) {
      'invalid_credentials' => const AppError('E-poçt və ya şifrə yanlışdır.'),
      'user_already_exists' || 'email_exists' => _emailTaken,
      'weak_password' => const AppError('Şifrə çox zəifdir. Daha uzun şifrə yaz.'),
      'same_password' => const AppError('Yeni şifrə köhnəsindən fərqli olmalıdır.'),
      'email_not_confirmed' => const AppError('Əvvəlcə e-poçtuna gələn linklə hesabını təsdiqlə.'),
      'over_request_rate_limit' || 'over_email_send_rate_limit' => _tooMany,
      _ => _unknown,
    };
  } on PostgrestException catch (e) {
    if (e.message.contains('NOTES_LIMIT')) throw const AppError('Ən çox 100 qeyd saxlamaq olar. Köhnələrdən birini sil.');
    if (e.message.contains('SEARCH_LIMIT')) throw const AppError('Ən çox 10 axtarış saxlamaq olar. Köhnəsini sil və yenidən cəhd et.');
    throw _unknown;
  } on StorageException {
    throw const AppError('Şəkil yüklənmədi. Başqa şəkil seç.');
  } catch (_) {
    // What is left is the network: no connection, no DNS, a timeout.
    throw offlineError;
  }
}
