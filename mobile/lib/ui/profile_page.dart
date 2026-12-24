import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'auth_page.dart';
import 'common.dart';
import 'cv_page.dart';
import 'opportunity_card.dart';
import 'story.dart';
import 'world_map.dart';

/// Who the person is, at a glance. Each part has its own small page to change it.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = store.profile;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: Center(
          child: store.signedIn
              ? EmptyNote(
                  icon: Icons.person_outline_rounded,
                  title: 'Profil yüklənmədi',
                  text: store.loadError,
                  button: 'Yenidən cəhd et',
                  onPressed: store.refresh,
                )
              : EmptyNote(
                  icon: Icons.person_outline_rounded,
                  title: 'Profil üçün daxil ol',
                  button: 'Daxil ol və ya hesab yarat',
                  onPressed: () => openAuth(context),
                ),
        ),
      );
    }
    final countries = visitedCountries(p, store.opportunities.where((o) => store.saved[o.id]?.status == 'accepted'));
    final margin = sideMargin(context);
    void edit(Widget page) => openPage<void>(context, page);
    final study = [
      if (occupations[p.occupation] case final now?) (Icons.work_outline_rounded, now),
      if (p.school.isNotEmpty) (Icons.school_outlined, p.school),
      if (p.field.isNotEmpty) (Icons.menu_book_outlined, p.field),
      if (p.country.isNotEmpty) (Icons.home_outlined, p.country),
      if (p.birthYear case final year?) (Icons.cake_outlined, '$year'),
      if (p.linkedin.isNotEmpty) (Icons.link_rounded, p.linkedin),
    ];
    final wishes = [
      for (final k in p.wantedKinds) ?kinds[k],
      if (p.duration == 'short') 'Qısa (5–21 gün)',
      if (p.duration == 'long') 'Uzun (2–12 ay)',
      if (p.fundedOnly) 'Xərclər tam qarşılansın',
      if (p.passport) 'Pasportum var',
      for (final c in p.destinations) '${Content.all.places[c]?.flag ?? ''} $c'.trim(),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          _Top(p, margin: margin),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p.missing.isNotEmpty) _Missing(p),
                _Part(
                  'Haqqımda',
                  empty: 'Təhsilin, təcrübən və nə axtardığın. AI köməkçi də buna baxır.',
                  onEdit: () => edit(_AboutEditor(p)),
                  child: p.about.isEmpty ? null : Text(p.about, style: context.text.bodyLarge),
                ),
                _Part(
                  'Maraqlarım',
                  empty: 'Hansı mövzular sənə maraqlıdır?',
                  onEdit: () => edit(_InterestsEditor(p)),
                  child: p.interests.isEmpty ? null : _Tags([for (final i in p.interests) topics[i] ?? i]),
                ),
                _Part(
                  'Əsas məlumat',
                  empty: 'Oxuduğun və ya işlədiyin yer, ölkən, yaşın.',
                  onEdit: () => edit(_BasicsEditor(p)),
                  child: study.isEmpty
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, (icon, text)) in study.indexed)
                              Padding(
                                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(icon, size: 20, color: context.look.muted),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(text, style: context.text.bodyMedium)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
                _Part(
                  'Dillər və bacarıqlar',
                  empty: 'Bildiyin dillər və bacardıqların. CV-nə də düşür.',
                  onEdit: () => edit(_SkillsEditor(p)),
                  child: p.languages.isEmpty && p.skills.isEmpty
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final l in p.languages) _LanguageLine(l.name, l.level),
                            if (p.languages.isNotEmpty && p.skills.isNotEmpty) const SizedBox(height: 12),
                            if (p.skills.isNotEmpty) _Tags(p.skills),
                          ],
                        ),
                ),
                _Part(
                  'Təcrübə',
                  empty: 'Keçmiş mübadilələr, könüllülük, layihələr.',
                  onEdit: () => edit(_ExperienceEditor(p)),
                  child: p.experiences.isEmpty
                      ? null
                      : Column(children: [for (final (i, e) in p.experiences.indexed) _ExperienceLine(e, last: i == p.experiences.length - 1)]),
                ),
                _Part(
                  'Axtardığım proqramlar',
                  empty: 'Növ, müddət və ölkə seç, uyğun olanlar önə keçsin.',
                  onEdit: () => edit(const _WishesPage()),
                  child: wishes.isEmpty ? null : _Tags(wishes),
                ),
                const Heading('Nailiyyətlərim'),
                _Badges(p, countries.length),
                Heading(
                  countries.isEmpty ? 'Səyahət xəritəm' : 'Səyahət xəritəm: ${countries.length} ölkə',
                  link: countries.isEmpty ? null : 'Paylaş',
                  onLink: () => edit(
                    StoryPage([
                      Story(
                        name: 'Gəzdiyim ölkələr',
                        big: '${countries.length}',
                        headline: 'ölkədə proqramda olmuşam',
                        facts: [
                          for (final c in countries.take(5)) '${Content.all.places[c]?.flag ?? ''} $c'.trim(),
                          if (countries.length > 5) 'və daha ${countries.length - 5}',
                        ],
                        countries: countries,
                      ),
                    ]),
                  ),
                ),
                _Travels(countries),
                const SizedBox(height: 16),
                LinkPanel([LinkRow(icon: Icons.badge_rounded, title: 'CV-mi hazırla', subtitle: 'Bu məlumatlardan PDF', onTap: () => edit(const CvPage()))]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo, name and numbers on the blue of the bar above.
class _Top extends StatefulWidget {
  const _Top(this.profile, {required this.margin});
  final Profile profile;
  final double margin;

  @override
  State<_Top> createState() => _TopState();
}

class _TopState extends State<_Top> {
  bool _busy = false;

  Future<void> _photo() async {
    final store = StoreScope.read(context);
    final has = widget.profile.avatarUrl.isNotEmpty;
    final remove = !has
        ? false
        : await showModalBottomSheet<bool>(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Başqa şəkil seç'), onTap: () => Navigator.pop(context, false)),
                  ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Şəkli sil'), onTap: () => Navigator.pop(context, true)),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
    if (remove == null || !mounted) return;
    Uint8List? jpeg;
    if (!remove) {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      setState(() => _busy = true);
      try {
        jpeg = await _square(await picked.readAsBytes());
      } on Exception {
        if (!mounted) return;
        setState(() => _busy = false);
        showMessage(context, 'Şəkil açılmadı. Başqa şəkil seç.');
        return;
      }
    }
    if (!mounted) return;
    setState(() => _busy = true);
    if (await attempt(context, () => store.backend.setPhoto(jpeg))) await store.refresh();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final items = StoreScope.of(context).saved.values;
    final sent = items.where((i) => i.status != 'saved').length;
    final accepted = items.where((i) => i.status == 'accepted').length;
    return ColoredBox(
      color: context.look.band,
      child: Padding(
        padding: EdgeInsets.fromLTRB(widget.margin, 6, widget.margin, 20),
        child: Column(
          children: [
            Semantics(
              button: true,
              label: p.avatarUrl.isEmpty ? 'Şəkil əlavə et' : 'Şəkli dəyiş',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: _busy ? null : _photo,
                child: SizedBox.square(
                  dimension: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // How much of the profile is filled in.
                      SizedBox.square(
                        dimension: 96,
                        child: CircularProgressIndicator(
                          value: _busy ? null : p.percent / 100,
                          strokeWidth: 4,
                          strokeCap: StrokeCap.round,
                          color: sun,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                      Avatar(url: p.avatarUrl, name: p.fullName, size: 82),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: context.look.card,
                            shape: BoxShape.circle,
                            border: Border.all(color: context.look.band, width: 3),
                          ),
                          child: Icon(Icons.photo_camera_rounded, size: 15, color: context.colors.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              p.fullName.isEmpty ? p.email : p.fullName,
              textAlign: TextAlign.center,
              style: context.text.headlineSmall!.copyWith(color: Colors.white),
            ),
            if (p.headline.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                p.headline,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium!.copyWith(color: const Color(0xFFDCE8FB)),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (value, label) in [(items.length, 'Saxlanılıb'), (sent, 'Müraciət'), (accepted, 'Qəbul')])
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        children: [
                          Text('$value', style: context.text.titleLarge!.copyWith(color: Colors.white)),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall!.copyWith(color: const Color(0xFFDCE8FB)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The next thing to fill in, one at a time.
class _Missing extends StatelessWidget {
  const _Missing(this.profile);
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final (text, page) = switch (p.missing.where((m) => m != 'şəkil').firstOrNull) {
      'maraqlar' => ('Maraqlarını seç', _InterestsEditor(p) as Widget),
      'haqqında' => ('Özün haqqında bir neçə cümlə yaz', _AboutEditor(p)),
      'dillər' => ('Bildiyin dilləri əlavə et', _SkillsEditor(p)),
      null => (null, null),
      _ => ('Əsas məlumatını tamamla', _BasicsEditor(p)),
    };
    if (text == null || page == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: () => openPage<void>(context, page),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profilin ${p.percent}% hazırdır', style: context.text.bodySmall),
                  Text('Növbəti: $text', style: context.text.titleSmall),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_rounded, color: context.colors.primary),
          ],
        ),
      ),
    );
  }
}

/// One part of the profile. An empty one says what belongs there and opens its form.
class _Part extends StatelessWidget {
  const _Part(this.title, {required this.empty, required this.onEdit, required this.child});
  final String title;
  final String empty;
  final VoidCallback onEdit;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Panel(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 16),
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
              ),
              IconButton(
                tooltip: '$title: dəyiş',
                onPressed: onEdit,
                icon: Icon(child == null ? Icons.add_rounded : Icons.edit_outlined, size: 20, color: context.colors.primary),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: child ?? Text(empty, style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
          ),
        ],
      ),
    ),
  );
}

class _Tags extends StatelessWidget {
  const _Tags(this.names);
  final List<String> names;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [for (final n in names) Tag(n, color: context.colors.primary)]);
}

/// The level as six steps, from A1 to C2.
class _LanguageLine extends StatelessWidget {
  const _LanguageLine(this.name, this.level);
  final String name;
  final String level;

  @override
  Widget build(BuildContext context) {
    final at = languageLevels.keys.toList().indexOf(level) + 1;
    return Semantics(
      label: '$name, ${languageLevels[level] ?? level}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(name, style: context.text.bodyMedium)),
            for (var i = 1; i <= 6; i++)
              Container(
                width: 14,
                height: 6,
                margin: const EdgeInsets.only(left: 3),
                decoration: BoxDecoration(color: i <= at ? context.colors.primary : context.look.line, borderRadius: BorderRadius.circular(3)),
              ),
            const SizedBox(width: 10),
            Text(languageLevels[level] ?? level, style: context.text.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _ExperienceLine extends StatelessWidget {
  const _ExperienceLine(this.item, {required this.last});
  final Experience item;
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
            ),
            if (!last) Expanded(child: Container(width: 2, color: context.look.line)),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: context.text.titleSmall),
                Text([item.org, item.country, ?item.year?.toString()].where((s) => s.isNotEmpty).join(', '), style: context.text.bodySmall),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// All badges; touching one says how it is earned.
class _Badges extends StatelessWidget {
  const _Badges(this.profile, this.countries);
  final Profile profile;
  final int countries;

  @override
  Widget build(BuildContext context) {
    final list = badges(profile, StoreScope.of(context).saved.values, countries);
    return Strip(
      children: [
        // The earned ones first.
        for (final b in [...list.where((b) => b.earned), ...list.where((b) => !b.earned)])
          SizedBox(
            width: 112 * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5).scale(1),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
              onTap: () => showMessage(context, b.earned ? '${b.name}: qazanılıb' : '${b.name}: ${b.how}'),
              child: Semantics(
                label: '${b.name}, ${b.earned ? 'qazanılıb' : b.how}',
                excludeSemantics: true,
                child: Column(
                  children: [
                    Opacity(
                      opacity: b.earned ? 1 : 0.3,
                      child: MediaQuery.withNoTextScaling(child: Text(b.emoji, style: const TextStyle(fontSize: 32))),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      b.name,
                      textAlign: TextAlign.center,
                      style: context.text.labelMedium!.copyWith(color: b.earned ? null : context.look.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The countries the person has been to, on the map.
class _Travels extends StatelessWidget {
  const _Travels(this.countries);
  final List<String> countries;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 170,
          child: ExcludeSemantics(
            child: IgnorePointer(child: WorldMap(zoom: 2.2, fills: {'AZ': sun, for (final c in countries) ?codeOf(c): context.colors.primary})),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Text(
            countries.isEmpty
                ? 'Qəbul olunduğun proqramların və təcrübəndəki ölkələrin rəngi burada dəyişəcək.'
                : [for (final c in countries) '${Content.all.places[c]?.flag ?? ''} $c'.trim()].join('   '),
            style: context.text.bodyMedium!.copyWith(color: countries.isEmpty ? context.look.muted : null),
          ),
        ),
      ],
    ),
  );
}

/// The frame of each form: the fields, and the button that saves them.
class _Editor extends StatelessWidget {
  const _Editor({required this.title, required this.children, required this.onSave});
  final String title;
  final List<Widget> children;

  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: PageList(children: children),
    bottomNavigationBar: Material(
      color: context.look.card,
      shape: Border(top: BorderSide(color: context.look.line)),
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: EdgeInsets.fromLTRB(sideMargin(context), 10, sideMargin(context), MediaQuery.viewInsetsOf(context).bottom),
          child: FilledButton(onPressed: onSave, child: const Text('Yadda saxla')),
        ),
      ),
    ),
  );
}

/// Saves and goes back.
Future<void> _saveAndClose(BuildContext context, Map<String, dynamic> values) async {
  FocusScope.of(context).unfocus();
  if (await attempt(context, () => StoreScope.read(context).updateProfile(values)) && context.mounted) Navigator.pop(context);
}

Widget _field(String label, TextEditingController controller, int max, {String? hint, TextInputType? keyboard}) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: Labelled(
    label,
    TextField(
      controller: controller,
      maxLength: max,
      keyboardType: keyboard,
      textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
      decoration: InputDecoration(hintText: hint, counterText: ''),
    ),
  ),
);

class _AboutEditor extends StatefulWidget {
  const _AboutEditor(this.profile);
  final Profile profile;

  @override
  State<_AboutEditor> createState() => _AboutEditorState();
}

class _AboutEditorState extends State<_AboutEditor> {
  late final _headline = TextEditingController(text: widget.profile.headline);
  late final _about = TextEditingController(text: widget.profile.about);

  @override
  void dispose() {
    _headline.dispose();
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Editor(
    title: 'Haqqımda',
    onSave: () => _saveAndClose(context, {'headline': _headline.text.trim(), 'about': _about.text.trim()}),
    children: [
      _field('Qısa təqdimat', _headline, 80, hint: 'Məs.: ADA Universitetində tələbə, ekologiya könüllüsü'),
      Labelled(
        'Haqqımda',
        TextField(
          controller: _about,
          minLines: 8,
          maxLines: 18,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Təhsil, təcrübə, bacarıqlar, könüllülük keçmişi…'),
        ),
        hint: 'AI köməkçi suallarını və rəylərini bu mətnə görə uyğunlaşdırır.',
      ),
    ],
  );
}

class _InterestsEditor extends StatefulWidget {
  const _InterestsEditor(this.profile);
  final Profile profile;

  @override
  State<_InterestsEditor> createState() => _InterestsEditorState();
}

class _InterestsEditorState extends State<_InterestsEditor> {
  late List<String> _chosen = widget.profile.interests;

  @override
  Widget build(BuildContext context) => _Editor(
    title: 'Maraqlarım',
    onSave: () => _saveAndClose(context, {'interests': _chosen}),
    children: [
      Text('Bir neçəsini seçə bilərsən.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
      const SizedBox(height: 12),
      ChoiceWrap(options: topics, chosen: _chosen, onChanged: (list) => setState(() => _chosen = list)),
    ],
  );
}

class _BasicsEditor extends StatefulWidget {
  const _BasicsEditor(this.profile);
  final Profile profile;

  @override
  State<_BasicsEditor> createState() => _BasicsEditorState();
}

class _BasicsEditorState extends State<_BasicsEditor> {
  late final _name = TextEditingController(text: widget.profile.fullName);
  late final _school = TextEditingController(text: widget.profile.school);
  late final _study = TextEditingController(text: widget.profile.field);
  late final _linkedin = TextEditingController(text: widget.profile.linkedin);
  late String? _country = widget.profile.country.isEmpty ? null : widget.profile.country;
  late int? _birthYear = widget.profile.birthYear;
  late String? _occupation = widget.profile.occupation.isEmpty ? null : widget.profile.occupation;

  @override
  void dispose() {
    for (final c in [_name, _school, _study, _linkedin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return showMessage(context, 'Adını və soyadını yaz.');
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    await _saveAndClose(context, {
      'full_name': _name.text.trim(),
      'country': _country ?? '',
      'prefs': {
        ...widget.profile.prefs,
        'birth_year': _birthYear,
        'occupation': _occupation,
        'school': text(_school),
        'field': text(_study),
        'linkedin': text(_linkedin),
      }..removeWhere((_, v) => v == null),
    });
  }

  @override
  Widget build(BuildContext context) {
    final year = StoreScope.of(context).now.year;
    const gap = SizedBox(height: 16);
    return _Editor(
      title: 'Əsas məlumat',
      onSave: _save,
      children: [
        _field('Ad Soyad', _name, 80),
        PickField(label: 'Hazırda', options: occupations, value: _occupation, onChanged: (o) => setState(() => _occupation = o)),
        gap,
        _field('Məktəb, universitet və ya iş yeri', _school, 120, hint: 'Məs.: ADA Universiteti'),
        _field('İxtisas və ya sahə', _study, 120, hint: 'Məs.: Beynəlxalq münasibətlər'),
        PickField(
          label: 'Yaşadığın ölkə',
          options: {for (final c in Content.all.countries) c: c, ?_country: ?_country},
          value: _country,
          onChanged: (c) => setState(() => _country = c),
        ),
        gap,
        PickField(
          label: 'Doğum ili',
          options: {for (var y = year - 12; y > year - 62; y--) '$y': '$y'},
          value: _birthYear?.toString(),
          onChanged: (y) => setState(() => _birthYear = y == null ? null : int.parse(y)),
        ),
        gap,
        _field('LinkedIn (istəyə bağlı)', _linkedin, 200, keyboard: TextInputType.url),
      ],
    );
  }
}

class _SkillsEditor extends StatefulWidget {
  const _SkillsEditor(this.profile);
  final Profile profile;

  @override
  State<_SkillsEditor> createState() => _SkillsEditorState();
}

class _SkillsEditorState extends State<_SkillsEditor> {
  static const _common = ['Komanda işi', 'Liderlik', 'Təqdimat', 'Layihə idarəetməsi', 'Sosial media', 'Dizayn', 'Fotoqrafiya', 'Tərcümə'];
  late List<({String name, String level})> _languages = widget.profile.languages;
  late List<String> _skills = widget.profile.skills;

  Widget _removable(List<String> names, void Function(int) remove) => Wrap(
    spacing: 8,
    children: [for (final (i, name) in names.indexed) InputChip(label: Text(name), onDeleted: () => remove(i), deleteButtonTooltipMessage: 'Sil')],
  );

  Future<void> _addLanguage() async {
    final added = await showModalBottomSheet<({String name, String level})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _LanguageSheet(),
    );
    if (added != null) setState(() => _languages = [..._languages.where((l) => l.name != added.name), added]);
  }

  Future<void> _addSkill() async {
    final skill = await askText(context, title: 'Bacarıq', label: 'Məs.: Komanda işi', action: 'Əlavə et', max: 60);
    if (skill != null && !_skills.contains(skill)) setState(() => _skills = [..._skills, skill]);
  }

  @override
  Widget build(BuildContext context) => _Editor(
    title: 'Dillər və bacarıqlar',
    onSave: () => _saveAndClose(context, {
      'prefs': {
        ...widget.profile.prefs,
        'languages': [
          for (final l in _languages) {'name': l.name, 'level': l.level},
        ],
        'skills': _skills,
      },
    }),
    children: [
      Heading('Dillər', link: 'Əlavə et', onLink: _addLanguage, top: 0),
      if (_languages.isEmpty) Text('Hələ dil yoxdur.', style: context.text.bodySmall),
      _removable([
        for (final l in _languages) '${l.name}, ${languageLevels[l.level] ?? l.level}',
      ], (i) => setState(() => _languages = [..._languages]..removeAt(i))),
      Heading('Bacarıqlar', link: 'Öz sözünlə', onLink: _addSkill),
      _removable(_skills, (i) => setState(() => _skills = [..._skills]..removeAt(i))),
      if (_common.any((s) => !_skills.contains(s))) ...[
        const SizedBox(height: 8),
        Text('Bir toxunuşla əlavə et', style: context.text.bodySmall),
        Wrap(
          spacing: 8,
          children: [
            for (final s in _common)
              if (!_skills.contains(s))
                ActionChip(avatar: const Icon(Icons.add_rounded, size: 18), label: Text(s), onPressed: () => setState(() => _skills = [..._skills, s])),
          ],
        ),
      ],
    ],
  );
}

class _ExperienceEditor extends StatefulWidget {
  const _ExperienceEditor(this.profile);
  final Profile profile;

  @override
  State<_ExperienceEditor> createState() => _ExperienceEditorState();
}

class _ExperienceEditorState extends State<_ExperienceEditor> {
  late List<Experience> _list = widget.profile.experiences;

  Future<void> _add() async {
    final added = await showModalBottomSheet<Experience>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _ExperienceSheet(),
    );
    if (added != null) setState(() => _list = [added, ..._list]);
  }

  @override
  Widget build(BuildContext context) => _Editor(
    title: 'Təcrübə',
    onSave: () => _saveAndClose(context, {
      'prefs': {
        ...widget.profile.prefs,
        'experiences': [for (final e in _list) e.toJson()],
      },
    }),
    children: [
      if (_list.isEmpty)
        Text('Keçmiş mübadilələr, könüllülük, layihələr. Kiçik təcrübə də sayılır.', style: context.text.bodyMedium!.copyWith(color: context.look.muted)),
      for (final (i, e) in _list.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(e.title, style: context.text.titleSmall),
          subtitle: Text([e.org, e.country, ?e.year?.toString()].where((s) => s.isNotEmpty).join(', '), style: context.text.bodySmall),
          trailing: IconButton(
            tooltip: 'Sil',
            icon: Icon(Icons.close_rounded, color: context.look.muted),
            onPressed: () => setState(() => _list = [..._list]..removeAt(i)),
          ),
        ),
      const SizedBox(height: 14),
      OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Təcrübə əlavə et')),
    ],
  );
}

/// The middle of the picture as a 256 px JPEG, like the photos the site saves.
Future<Uint8List> _square(Uint8List bytes) async {
  const size = 256;
  final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
  final side = (image.width < image.height ? image.width : image.height).toDouble();
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    ui.Rect.fromLTWH((image.width - side) / 2, (image.height - side) / 2, side, side),
    ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final small = await recorder.endRecording().toImage(size, size);
  final raw = (await small.toByteData())!;
  return img.encodeJpg(img.Image.fromBytes(width: size, height: size, bytes: raw.buffer, numChannels: 4), quality: 85);
}

/// Several of a few values.
class ChoiceWrap extends StatelessWidget {
  const ChoiceWrap({super.key, required this.options, required this.chosen, required this.onChanged});
  final Map<String, String> options;
  final List<String> chosen;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final MapEntry(key: id, value: name) in options.entries)
        FilterChip(
          label: Text(name),
          selected: chosen.contains(id),
          onSelected: (on) => onChanged(
            on
                ? [...chosen, id]
                : [
                    for (final c in chosen)
                      if (c != id) c,
                  ],
          ),
        ),
    ],
  );
}

class _LanguageSheet extends StatefulWidget {
  const _LanguageSheet();

  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> {
  static const _common = ['Azərbaycan', 'İngilis', 'Rus', 'Türk', 'Alman', 'Fransız', 'İspan', 'İtalyan'];
  final _name = TextEditingController();
  String _level = 'B1';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Sheet(
    title: 'Dil əlavə et',
    children: [
      TextField(
        controller: _name,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'Dil', counterText: ''),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [for (final l in _common) ActionChip(label: Text(l), onPressed: () => setState(() => _name.text = l))],
      ),
      const SizedBox(height: 10),
      Text('Səviyyə', style: context.text.titleSmall),
      Wrap(
        spacing: 8,
        children: [
          for (final MapEntry(key: id, value: name) in languageLevels.entries)
            ChoiceChip(label: Text(name), selected: _level == id, onSelected: (_) => setState(() => _level = id)),
        ],
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _name.text.trim().isEmpty ? null : () => Navigator.pop(context, (name: _name.text.trim(), level: _level)),
        child: const Text('Əlavə et'),
      ),
    ],
  );
}

class _ExperienceSheet extends StatefulWidget {
  const _ExperienceSheet();

  @override
  State<_ExperienceSheet> createState() => _ExperienceSheetState();
}

class _ExperienceSheetState extends State<_ExperienceSheet> {
  final _title = TextEditingController();
  final _org = TextEditingController();
  final _country = TextEditingController();
  final _year = TextEditingController();

  @override
  void dispose() {
    for (final c in [_title, _org, _country, _year]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Sheet(
    title: 'Təcrübə əlavə et',
    children: [
      for (final (label, controller, max) in [('Nə idi? Məs.: Gənclər mübadiləsi "Green Minds"', _title, 120), ('Təşkilat', _org, 120), ('Ölkə', _country, 60)])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: controller,
            maxLength: max,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: label, counterText: ''),
          ),
        ),
      TextField(
        controller: _year,
        maxLength: 4,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(hintText: 'İl', counterText: ''),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _title.text.trim().isEmpty
            ? null
            : () =>
                  Navigator.pop(context, Experience(_title.text.trim(), org: _org.text.trim(), country: _country.text.trim(), year: int.tryParse(_year.text))),
        child: const Text('Əlavə et'),
      ),
    ],
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: context.text.titleLarge),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

/// What suits the person. Every choice is saved at once.
class _WishesPage extends StatelessWidget {
  const _WishesPage();

  @override
  Widget build(BuildContext context) {
    final p = StoreScope.of(context).profile;
    if (p == null) return const Scaffold();
    Future<void> set(String key, Object? value) => attempt(context, () => StoreScope.read(context).updatePrefs({key: value}));
    return Scaffold(
      appBar: AppBar(title: const Text('Axtardığım proqramlar')),
      body: PageList(
        children: [
          Text('Uyğun olanlar siyahıda önə keçir. Hər seçim dərhal yadda qalır.', style: context.text.bodySmall),
          const Heading('Hansı növlər maraqlıdır?', top: 14),
          ChoiceWrap(options: kinds, chosen: p.wantedKinds, onChanged: (list) => set('kinds', list)),
          const Heading('Müddət'),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'short', label: Text('Qısa')),
              ButtonSegment(value: 'long', label: Text('Uzun')),
              ButtonSegment(value: 'any', label: Text('Fərq etmir')),
            ],
            selected: {
              const {'short', 'long'}.contains(p.duration) ? p.duration : 'any',
            },
            onSelectionChanged: (d) => set('duration', d.first),
          ),
          const SizedBox(height: 6),
          Text('Qısa: 5–21 gün, mübadilə və təlim. Uzun: 2–12 ay, könüllülük.', style: context.text.bodySmall),
          const SizedBox(height: 16),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text('Yalnız xərcləri tam qarşılanan', style: context.text.titleSmall),
                  value: p.fundedOnly,
                  onChanged: (on) => set('funded_only', on),
                ),
                const Divider(indent: 16),
                SwitchListTile(
                  title: Text('Etibarlı xarici pasportum var', style: context.text.titleSmall),
                  value: p.passport,
                  onChanged: (on) => set('passport', on),
                ),
              ],
            ),
          ),
          const Heading('Getmək istədiyin ölkələr'),
          ChoiceWrap(
            options: {
              for (final c in Content.all.countries)
                if (c != 'Azərbaycan') c: c,
            },
            chosen: p.destinations,
            onChanged: (list) => set('destinations', list),
          ),
        ],
      ),
    );
  }
}
