import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final margin = sideMargin(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(margin, 16, margin, 24),
        children: [
          store.signedIn ? const _Account() : const _SignIn(),
          const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
              title: Text('Son tarix xatırlatmaları', style: context.text.titleSmall),
              subtitle: Text('Siyahındakı fürsətin bağlanmasına 7, 3 və 1 gün qalanda bildiriş gəlir.', style: context.text.bodySmall),
              value: store.remindersOn,
              onChanged: (on) async {
                if (await store.setReminders(on) || !context.mounted) return;
                showMessage(context, 'Telefon bildirişlərə icazə vermir. Tənzimləmələr → Tətbiqlər → Openly bölməsində aç.');
              },
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Görünüş', style: context.text.titleSmall),
                const SizedBox(height: 10),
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
              ],
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              title: Text('Openly saytı', style: context.text.titleSmall),
              subtitle: Text('Xəritə, bələdçilər, icma və profilin', style: context.text.bodySmall),
              trailing: Icon(Icons.open_in_new_rounded, size: 20, color: context.look.muted),
              onTap: () => openLink(context, '$siteUrl/app'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignIn extends StatelessWidget {
  const _SignIn();

  @override
  Widget build(BuildContext context) => Panel(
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
  );
}

class _Account extends StatelessWidget {
  const _Account();

  @override
  Widget build(BuildContext context) {
    final account = StoreScope.of(context).backend;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (account.fullName.isNotEmpty) Text(account.fullName, style: context.text.titleMedium),
          Text(account.email, style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
            onPressed: () => attempt(context, account.signOut),
            child: const Text('Hesabdan çıx'),
          ),
        ],
      ),
    );
  }
}
