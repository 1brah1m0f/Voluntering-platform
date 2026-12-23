import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';

Future<void> openAuth(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const AuthPage()));

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

String? _checkEmail(String? value) => _emailPattern.hasMatch(value?.trim() ?? '') ? null : 'E-poçt ünvanı düzgün görünmür.';

/// Signing in, and making an account.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final Store _store = StoreScope.read(context);
  bool _register = false;

  /// A student account starts with scholarships and universities abroad.
  bool _student = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  /// The address that still has to be confirmed.
  String? _confirm;

  @override
  void initState() {
    super.initState();
    // Signing in with Google finishes in the browser, outside this page's own calls.
    _store
      ..signInError = null
      ..addListener(_storeChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _storeChanged() {
    if (!mounted) return;
    if (_store.signInError case final error?) {
      _store.signInError = null;
      setState(() => _error = error);
    }
    if (!_store.signedIn) return;
    _store.removeListener(_storeChanged);
    // The password reset dialog may be open above this page.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    await _run(() async {
      final email = _email.text.trim();
      if (!_register) return _store.backend.signIn(email, _password.text);
      final signedIn = await _store.backend.signUp(_name.text.trim(), email, _password.text, student: _student);
      if (!signedIn && mounted) setState(() => _confirm = email);
    });
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } on AppError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final margin = sideMargin(context, width: 440);
    return Scaffold(
      appBar: AppBar(),
      body: _confirm != null
          ? Center(
              child: SingleChildScrollView(
                child: EmptyNote(
                  icon: Icons.mark_email_unread_rounded,
                  title: 'E-poçtunu təsdiqlə',
                  text: '$_confirm ünvanına təsdiq linki göndərdik. Linkə keç, sonra bura qayıdıb daxil ol.',
                  button: 'Daxil ol',
                  onPressed: () => setState(() {
                    _confirm = null;
                    _register = false;
                  }),
                ),
              ),
            )
          : Form(
              key: _form,
              child: AutofillGroup(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(margin, 28, margin, 28),
                  children: [
                    Text(_register ? 'Hesab yarat' : 'Xoş gəldin', style: context.text.headlineSmall),
                    const SizedBox(height: 6),
                    Text(
                      _register ? 'Pulsuzdur. Siyahın telefonda da, saytda da eyni olacaq.' : 'Saytdakı hesabınla daxil ol.',
                      style: context.text.bodyMedium!.copyWith(color: context.look.muted),
                    ),
                    const SizedBox(height: 24),
                    if (_register) ...[
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('Könüllülük')),
                          ButtonSegment(value: true, label: Text('Xaricdə təhsil')),
                        ],
                        selected: {_student},
                        onSelectionChanged: (s) => setState(() => _student = s.first),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _student ? 'Tələbə hesabı: təqaüdlər, universitetlər, yol xəritəsi və şəxsi plan.' : 'Adi hesab: könüllülük, mübadilə və təlimlər.',
                        style: context.text.bodySmall,
                      ),
                      const SizedBox(height: 18),
                    ],
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () {
                              // The server changes only accounts that were just created.
                              _store.claimStudent = _register && _student;
                              _run(_store.backend.signInWithGoogle);
                            },
                      icon: Image.asset('assets/brand/google.png', width: 20, height: 20, excludeFromSemantics: true),
                      label: const Text('Google ilə davam et'),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text('və ya e-poçtla', style: context.text.bodySmall),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_register) ...[
                      Labelled(
                        'Ad Soyad',
                        TextFormField(
                          controller: _name,
                          autofillHints: const [AutofillHints.name],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          maxLength: 80,
                          decoration: const InputDecoration(counterText: ''),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Adını və soyadını yaz.' : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Labelled(
                      'E-poçt',
                      TextFormField(
                        controller: _email,
                        autofillHints: const [AutofillHints.email],
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: _checkEmail,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Labelled(
                      'Şifrə',
                      TextFormField(
                        controller: _password,
                        autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                        obscureText: !_showPassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          hintText: _register ? 'Ən azı 6 simvol' : null,
                          suffixIcon: IconButton(
                            tooltip: _showPassword ? 'Şifrəni gizlət' : 'Şifrəni göstər',
                            icon: Icon(_showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 6 ? 'Şifrə ən azı 6 simvol olmalıdır.' : null,
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Semantics(
                        liveRegion: true,
                        child: Text(_error!, style: context.text.bodyMedium!.copyWith(color: context.look.urgent)),
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                          : Text(_register ? 'Qeydiyyatdan keç' : 'Daxil ol'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => setState(() {
                        _register = !_register;
                        _error = null;
                      }),
                      child: Text(_register ? 'Artıq hesabım var' : 'Hesab yarat'),
                    ),
                    if (!_register) TextButton(onPressed: _forgotten, child: const Text('Şifrəmi unutmuşam')),
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _forgotten() => showDialog<void>(
    context: context,
    builder: (_) => _ResetDialog(email: _email.text.trim(), send: _store.backend.sendPasswordReset),
  );
}

/// The link in the e-mail opens the site, where the new password is chosen.
class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.email, required this.send});
  final String email;
  final Future<void> Function(String email) send;

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final problem = _checkEmail(_email.text);
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    try {
      await widget.send(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } on AppError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_sent ? 'E-poçtuna bax' : 'Şifrəni bərpa et', style: context.text.titleLarge),
    content: _sent
        ? Text(
            '${_email.text.trim()} ünvanında hesab varsa, yeni şifrə üçün link göndərdik. Şifrəni saytda təyin et, sonra bura qayıt.',
            style: context.text.bodyMedium,
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('E-poçtunu yaz, yeni şifrə təyin etmək üçün link göndərək.', style: context.text.bodyMedium),
              const SizedBox(height: 14),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                onSubmitted: (_) => _busy ? null : _send(),
                decoration: InputDecoration(hintText: 'sen@example.com', errorText: _error, errorMaxLines: 3),
              ),
            ],
          ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(_sent ? 'Bağla' : 'Ləğv et')),
      if (!_sent) TextButton(onPressed: _busy ? null : _send, child: const Text('Link göndər')),
    ],
  );
}
