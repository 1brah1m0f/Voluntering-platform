import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/config.dart';
import '../data/filters.dart';
import '../data/store.dart';
import '../theme.dart';
import 'ai_pages.dart';
import 'auth_page.dart';
import 'calendar_page.dart';
import 'common.dart';
import 'community_page.dart';
import 'cv_page.dart';
import 'documents_page.dart';
import 'learn_pages.dart';
import 'local_pages.dart';
import 'map_page.dart';
import 'notes_page.dart';
import 'profile_page.dart';
import 'quiz_page.dart';

/// Everything that has no tab of its own.
class MenuPage extends StatelessWidget {
  const MenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final profile = store.profile;
    void go(Widget page) => openPage<void>(context, page);
    return Scaffold(
      appBar: AppBar(title: const Text('Menyu')),
      body: PageList(
        children: [
          if (!store.signedIn)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Hesabına daxil ol', style: context.text.titleMedium),
                  const SizedBox(height: 4),
                  Text('Siyahın və qeydlərin telefonda da, saytda da eyni olsun.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
                  const SizedBox(height: 14),
                  FilledButton(onPressed: () => openAuth(context), child: const Text('Daxil ol və ya hesab yarat')),
                ],
              ),
            )
          else
            Panel(
              onTap: () => go(const ProfilePage()),
              child: Row(
                children: [
                  Avatar(url: profile?.avatarUrl ?? '', name: profile?.fullName ?? '', size: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text((profile?.fullName ?? '').isEmpty ? store.backend.email : profile!.fullName, style: context.text.titleMedium),
                        Text(profile == null ? 'Profil' : 'Profil ${profile.percent}% hazırdır', style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.look.muted),
                ],
              ),
            ),
          if (store.waiting > 0) ...[const SizedBox(height: 14), const WaitingNote()],
          const Heading('Kəşf et', top: 20),
          LinkPanel([
            LinkRow(icon: Icons.volunteer_activism_rounded, title: 'Yerli proqramlar', onTap: () => go(const LocalProgramsPage())),
            LinkRow(icon: Icons.map_rounded, title: 'Xəritə', onTap: () => go(const MapPage())),
            LinkRow(icon: Icons.calendar_month_rounded, title: 'Təqvim', onTap: () => go(const CalendarPage())),
            LinkRow(icon: Icons.menu_book_rounded, title: 'Bələdçilər və proqramlar', onTap: () => go(const LearnPage())),
            LinkRow(icon: Icons.quiz_rounded, title: quizTitle, onTap: () => go(const QuizPage())),
            LinkRow(icon: Icons.groups_rounded, title: 'İcma', onTap: () => go(const CommunityPage())),
          ]),
          const Heading('Mənim'),
          LinkPanel([
            LinkRow(icon: Icons.edit_note_rounded, title: 'Məktub və yoxlama', onTap: () => go(const AiPage())),
            LinkRow(icon: Icons.folder_rounded, title: 'Sənədlərim', onTap: () => go(const DocumentsPage())),
            LinkRow(icon: Icons.badge_rounded, title: 'CV-m', onTap: () => store.signedIn ? go(const CvPage()) : openAuth(context)),
            LinkRow(icon: Icons.sticky_note_2_rounded, title: 'Qeydlərim', onTap: () => go(const NotesPage())),
            LinkRow(icon: Icons.settings_rounded, title: 'Parametrlər', onTap: () => go(const SettingsPage())),
          ]),
          const SizedBox(height: 16),
          LinkPanel([LinkRow(icon: Icons.public_rounded, title: 'Openly saytı', outside: true, onTap: () => openLink(context, siteUrl))]),
        ],
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _refused = 'Telefon bildirişlərə icazə vermir. Tənzimləmələr → Tətbiqlər → Openly bölməsində aç.';

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final profile = store.profile;
    Widget toggle(String title, String text, bool on, ValueChanged<bool> change) => SwitchListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      title: Text(title, style: context.text.titleSmall),
      subtitle: Text(text, style: context.text.bodySmall),
      value: on,
      onChanged: change,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Parametrlər')),
      body: PageList(
        children: [
          const Heading('Telefon bildirişləri', top: 4),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                toggle(
                  'Yeni fürsətlər',
                  profile == null || profile.interests.isEmpty
                      ? 'Yeni elan çıxanda, app bağlı olsa da.'
                      : 'Maraqlarına uyğun yeni elan çıxanda, app bağlı olsa da.',
                  store.newOpeningsOn,
                  (on) async {
                    if (await store.setNewOpenings(on) || !context.mounted) return;
                    showMessage(context, _refused);
                  },
                ),
                const Divider(indent: 16),
                toggle('Son tarix xatırlatmaları', 'Siyahındakı fürsətin bağlanmasına 7, 3 və 1 gün qalanda telefona bildiriş gəlir.', store.remindersOn, (
                  on,
                ) async {
                  if (await store.setReminders(on) || !context.mounted) return;
                  showMessage(context, _refused);
                }),
              ],
            ),
          ),
          if (profile != null) ...[
            const Heading('E-poçt bildirişləri'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  toggle(
                    'Yeni fürsətlər',
                    'Maraqlarına uyğun yeni fürsətlərin xülasəsi.',
                    !profile.digestOff,
                    (on) => attempt(context, () => store.updateProfile({'digest_opt_out': !on})),
                  ),
                  const Divider(indent: 16),
                  toggle(
                    'Son tarixlər',
                    'Saxladığın fürsətin son tarixinə 7, 3 və 1 gün qalanda.',
                    !profile.remindersOff,
                    (on) => attempt(context, () => store.updateProfile({'reminders_opt_out': !on})),
                  ),
                ],
              ),
            ),
          ],
          const Heading('Görünüş'),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Telefon kimi')),
              ButtonSegment(value: ThemeMode.light, label: Text('Açıq')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Tünd')),
            ],
            selected: {store.themeMode},
            onSelectionChanged: (chosen) => store.setTheme(chosen.first),
          ),
          if (store.signedIn) ...[
            const Heading('Hesab'),
            LinkPanel([
              LinkRow(
                icon: Icons.key_rounded,
                title: 'Şifrəni dəyiş',
                subtitle: 'Google ilə daxil olursansa, e-poçtla giriş üçün şifrə təyin et',
                onTap: () => _password(context),
              ),
              LinkRow(icon: Icons.logout_rounded, title: 'Hesabdan çıx', subtitle: store.backend.email, onTap: () => _signOut(context)),
              LinkRow(
                icon: Icons.delete_forever_rounded,
                title: 'Hesabı sil',
                subtitle: 'Profilin və bütün məlumatların həmişəlik silinir',
                color: context.look.urgent,
                onTap: () => openPage<void>(context, const DeleteAccountPage()),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Future<void> _password(BuildContext context) async {
    final store = StoreScope.read(context);
    final password = await showDialog<String>(context: context, builder: (_) => const _PasswordDialog());
    if (password == null || !context.mounted) return;
    if (await attempt(context, () => store.backend.changePassword(password)) && context.mounted) showMessage(context, 'Şifrən yeniləndi');
  }

  Future<void> _signOut(BuildContext context) async {
    final store = StoreScope.read(context);
    final waiting = store.waiting;
    if (waiting > 0 && !await confirm(context, '$waiting dəyişiklik hələ göndərilməyib. Yenidən bu hesaba daxil olanda göndəriləcək.', 'Hesabdan çıx')) return;
    if (!context.mounted) return;
    if (await attempt(context, store.backend.signOut) && context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _done() {
    final error = _first.text.length < 6 ? 'Şifrə ən azı 6 simvol olmalıdır.' : (_first.text != _second.text ? 'Şifrələr eyni deyil.' : null);
    if (error == null) return Navigator.pop(context, _first.text);
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Yeni şifrə', style: context.text.titleLarge),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _first,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(hintText: 'Yeni şifrə'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _second,
            obscureText: true,
            onSubmitted: (_) => _done(),
            decoration: InputDecoration(hintText: 'Yeni şifrəni təkrarla', errorText: _error, errorMaxLines: 2),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ləğv et')),
      TextButton(onPressed: _done, child: const Text('Yadda saxla')),
    ],
  );
}

/// Says what is lost, and asks to type a word, because it can't be taken back.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  static const _word = 'sil';
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await StoreScope.read(context).deleteAccount();
      if (!mounted) return;
      showMessage(context, 'Hesabın silindi');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AppError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Hesabı sil')),
      body: PageList(
        children: [
          Text('Hesabın həmişəlik silinəcək', style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(StoreScope.of(context).backend.email, style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          Points(
            'Bunlar tətbiqdən də, saytdan da silinir',
            const [
              'Profilin, şəklin və CV məlumatların',
              'Siyahın, qeydlərin, məktubların və axtarışların',
              'Sual-cavabda yazdıqların, icma profilin və izləmələrin',
            ],
            icon: Icons.remove_circle_outline_rounded,
            color: context.look.urgent,
          ),
          const SizedBox(height: 14),
          Text(
            'Geri qaytarmaq mümkün olmayacaq. Müraciət etdiyin proqramlara təsir etmir. “Sənədlərim” bölməsindəki fayllar telefonda qalır, onları orada ayrıca silə bilərsən.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 24),
          Labelled(
            'Təsdiq üçün "$_word" yaz',
            TextField(
              controller: _text,
              enabled: !_busy,
              autocorrect: false,
              decoration: const InputDecoration(hintText: _word),
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 14), Notice(_error!, icon: Icons.error_outline_rounded, color: context.look.urgent)],
          const SizedBox(height: 18),
          ListenableBuilder(
            listenable: _text,
            builder: (context, _) => FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.look.urgent, foregroundColor: context.look.card),
              onPressed: _busy || plain(_text.text.trim()) != _word ? null : _delete,
              child: Text(_busy ? 'Silinir…' : 'Hesabımı sil'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Saxla')),
        ],
      ),
    ),
  );
}
