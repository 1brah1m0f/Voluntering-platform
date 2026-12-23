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

/// What the person tells about themselves, and what they have done so far.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final profile = store.profile;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Profil'),
          bottom: profile == null
              ? null
              : const TabBar(
                  tabs: [
                    Tab(text: 'Profil'),
                    Tab(text: 'Tərcihlər'),
                    Tab(text: 'Mənim yolum'),
                  ],
                ),
        ),
        body: profile == null
            ? Center(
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
              )
            : TabBarView(
                children: [
                  _Form(profile, key: ValueKey(store.userId)),
                  _Wishes(profile),
                  _Journey(profile),
                ],
              ),
      ),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form(this.profile, {super.key});
  final Profile profile;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> with AutomaticKeepAliveClientMixin {
  late final _name = TextEditingController(text: widget.profile.fullName);
  late final _headline = TextEditingController(text: widget.profile.headline);
  late final _about = TextEditingController(text: widget.profile.about);
  late final _school = TextEditingController(text: widget.profile.school);
  late final _field = TextEditingController(text: widget.profile.field);
  late final _linkedin = TextEditingController(text: widget.profile.linkedin);
  late String? _country = widget.profile.country.isEmpty ? null : widget.profile.country;
  late List<String> _interests = widget.profile.interests;
  late int? _birthYear = widget.profile.birthYear;
  late String? _occupation = widget.profile.occupation.isEmpty ? null : widget.profile.occupation;
  late List<({String name, String level})> _languages = widget.profile.languages;
  late List<String> _skills = widget.profile.skills;
  late List<Experience> _experiences = widget.profile.experiences;
  bool _changed = false;
  bool _photoBusy = false;

  @override
  bool get wantKeepAlive => true;

  List<TextEditingController> get _fields => [_name, _headline, _about, _school, _field, _linkedin];

  @override
  void initState() {
    super.initState();
    for (final f in _fields) {
      f.addListener(_touched);
    }
  }

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  void _touched() {
    // Moving the cursor also calls this.
    if (!_changed && _textChanged) setState(() => _changed = true);
  }

  bool get _textChanged {
    final p = widget.profile;
    final before = [p.fullName, p.headline, p.about, p.school, p.field, p.linkedin];
    return [for (final (i, f) in _fields.indexed) f.text.trim() != before[i]].contains(true);
  }

  void _set(VoidCallback change) => setState(() {
    change();
    _changed = true;
  });

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return showMessage(context, 'Adını və soyadını yaz.');
    FocusScope.of(context).unfocus();
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final prefs = {
      ...widget.profile.prefs,
      'birth_year': _birthYear,
      'occupation': _occupation,
      'school': text(_school),
      'field': text(_field),
      'linkedin': text(_linkedin),
      'languages': [
        for (final l in _languages) {'name': l.name, 'level': l.level},
      ],
      'skills': _skills,
      'experiences': [for (final e in _experiences) e.toJson()],
    }..removeWhere((_, v) => v == null);
    final done = await attempt(
      context,
      () => StoreScope.read(context).updateProfile({
        'full_name': _name.text.trim(),
        'headline': _headline.text.trim(),
        'country': _country ?? '',
        'interests': _interests,
        'about': _about.text.trim(),
        'prefs': prefs,
      }),
    );
    if (!done || !mounted) return;
    setState(() => _changed = false);
    showMessage(context, 'Yadda saxlanıldı');
  }

  Future<void> _photo() async {
    final store = StoreScope.read(context);
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() => _photoBusy = true);
    try {
      final jpeg = await _square(await picked.readAsBytes());
      if (mounted && await attempt(context, () => store.backend.setPhoto(jpeg))) await store.refresh();
    } on Exception {
      if (mounted) showMessage(context, 'Şəkil açılmadı. Başqa şəkil seç.');
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    final store = StoreScope.read(context);
    if (await attempt(context, () => store.backend.setPhoto(null))) await store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = widget.profile;
    final year = StoreScope.of(context).now.year;
    return Column(
      children: [
        Expanded(
          child: PageList(
            children: [
              Row(
                children: [
                  Avatar(url: p.avatarUrl, name: p.fullName, size: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.email, style: context.text.bodySmall),
                        Wrap(
                          spacing: 16,
                          children: [
                            TextButton(
                              style: flatButton,
                              onPressed: _photoBusy ? null : _photo,
                              child: Text(_photoBusy ? 'Yüklənir…' : (p.avatarUrl.isEmpty ? 'Şəkil əlavə et' : 'Şəkli dəyiş')),
                            ),
                            if (p.avatarUrl.isNotEmpty && !_photoBusy) TextButton(style: flatButton, onPressed: _removePhoto, child: const Text('Sil')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (p.missing.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Profilin ${p.percent}% hazırdır. Qalıb: ${p.missing.join(', ')}.', style: context.text.bodySmall),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: p.percent / 100,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    backgroundColor: context.look.line,
                  ),
                ),
              ],
              const Heading('Maraq sahələri'),
              ChoiceWrap(options: topics, chosen: _interests, onChanged: (list) => _set(() => _interests = list)),
              const Heading('Əsas məlumat'),
              _text('Ad Soyad', _name, 80),
              _gap,
              _text('Qısa təqdimat', _headline, 80, hint: 'Məs.: ADA Universitetində tələbə, ekologiya könüllüsü'),
              _gap,
              PickField(
                label: 'Yaşadığın ölkə',
                options: {for (final c in Content.all.countries) c: c, ?_country: ?_country},
                value: _country,
                onChanged: (c) => _set(() => _country = c),
              ),
              _gap,
              PickField(
                label: 'Doğum ili',
                options: {for (var y = year - 12; y > year - 62; y--) '$y': '$y'},
                value: _birthYear?.toString(),
                onChanged: (y) => _set(() => _birthYear = y == null ? null : int.parse(y)),
              ),
              _gap,
              PickField(label: 'Hazırda', options: occupations, value: _occupation, onChanged: (o) => _set(() => _occupation = o)),
              _gap,
              _text('Məktəb, universitet və ya iş yeri', _school, 120, hint: 'Məs.: ADA Universiteti'),
              _gap,
              _text('İxtisas və ya sahə', _field, 120, hint: 'Məs.: Beynəlxalq münasibətlər'),
              _gap,
              _text('LinkedIn (istəyə bağlı)', _linkedin, 200, keyboard: TextInputType.url),
              const Heading('Haqqımda'),
              Text('AI köməkçi suallarını və rəylərini bu mətnə görə uyğunlaşdırır. Nə qədər konkret, o qədər yaxşı.', style: context.text.bodySmall),
              const SizedBox(height: 8),
              TextField(
                controller: _about,
                minLines: 5,
                maxLines: 14,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Təhsil, təcrübə, bacarıqlar, könüllülük keçmişi…'),
              ),
              Heading('Dillər', link: 'Əlavə et', onLink: _addLanguage, top: 14),
              if (_languages.isEmpty) Text('Hələ dil yoxdur.', style: context.text.bodySmall),
              _removable([
                for (final l in _languages) '${l.name}, ${languageLevels[l.level] ?? l.level}',
              ], (i) => _set(() => _languages = [..._languages]..removeAt(i))),
              Heading('Bacarıqlar', link: 'Əlavə et', onLink: _addSkill, top: 14),
              if (_skills.isEmpty) Text('Hələ bacarıq yoxdur.', style: context.text.bodySmall),
              _removable(_skills, (i) => _set(() => _skills = [..._skills]..removeAt(i))),
              Heading('Təcrübə', link: 'Əlavə et', onLink: _addExperience, top: 14),
              if (_experiences.isEmpty) Text('Keçmiş mübadilələr, könüllülük, layihələr.', style: context.text.bodySmall),
              for (final (i, e) in _experiences.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.title, style: context.text.titleSmall),
                  subtitle: Text([e.org, e.country, ?e.year?.toString()].where((s) => s.isNotEmpty).join(', '), style: context.text.bodySmall),
                  trailing: IconButton(
                    tooltip: 'Sil',
                    icon: Icon(Icons.close_rounded, color: context.look.muted),
                    onPressed: () => _set(() => _experiences = [..._experiences]..removeAt(i)),
                  ),
                ),
            ],
          ),
        ),
        if (_changed)
          Material(
            color: context.look.card,
            shape: Border(top: BorderSide(color: context.look.line)),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: sideMargin(context), vertical: 10),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _save, child: const Text('Yadda saxla')),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static const _gap = SizedBox(height: 16);

  Widget _text(String label, TextEditingController controller, int max, {String? hint, TextInputType? keyboard}) => Labelled(
    label,
    TextField(
      controller: controller,
      maxLength: max,
      keyboardType: keyboard,
      textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
      decoration: InputDecoration(hintText: hint, counterText: ''),
    ),
  );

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
    if (added != null) _set(() => _languages = [..._languages.where((l) => l.name != added.name), added]);
  }

  Future<void> _addSkill() async {
    final skill = await askText(context, title: 'Bacarıq', label: 'Məs.: Komanda işi', action: 'Əlavə et', max: 60);
    if (skill != null && !_skills.contains(skill)) _set(() => _skills = [..._skills, skill]);
  }

  Future<void> _addExperience() async {
    final added = await showModalBottomSheet<Experience>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _ExperienceSheet(),
    );
    if (added != null) _set(() => _experiences = [added, ..._experiences]);
  }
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
class _Wishes extends StatelessWidget {
  const _Wishes(this.profile);
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    Future<void> set(String key, Object? value) => attempt(context, () => StoreScope.read(context).updatePrefs({key: value}));
    return PageList(
      children: [
        Text('Bu seçimlər sənə uyğun fürsətləri dəyişir. Dərhal yadda qalır.', style: context.text.bodySmall),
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
    );
  }
}

/// Applications so far, badges, and countries.
class _Journey extends StatelessWidget {
  const _Journey(this.profile);
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final items = store.saved.values;
    final sent = items.where((i) => i.status != 'saved').length;
    final accepted = items.where((i) => i.status == 'accepted').length;
    final countries = visitedCountries(profile, store.opportunities.where((o) => store.saved[o.id]?.status == 'accepted'));
    final list = badges(profile, items, countries.length);
    return PageList(
      children: [
        Panel(
          child: Row(
            children: [
              for (final (value, label) in [
                ('$sent', 'Müraciət'),
                ('$accepted', 'Qəbul'),
                (sent == 0 ? '–' : '${(accepted / sent * 100).round()}%', 'Qəbul faizi'),
              ])
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      children: [
                        Text(value, style: context.text.headlineSmall),
                        Text(label, textAlign: TextAlign.center, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Heading('Nailiyyətlər: ${list.where((b) => b.earned).length}/${list.length}'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final b in list)
                ListTile(
                  leading: ExcludeSemantics(
                    child: Opacity(
                      opacity: b.earned ? 1 : 0.35,
                      child: Text(b.emoji, style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                  title: Text(b.name, style: context.text.titleSmall!.copyWith(color: b.earned ? null : context.look.muted)),
                  subtitle: Text(b.how, style: context.text.bodySmall),
                  trailing: b.earned ? Icon(Icons.check_circle_rounded, color: context.look.good, semanticLabel: 'Qazanılıb') : null,
                ),
            ],
          ),
        ),
        const Heading('Səyahət pasportum'),
        if (countries.isEmpty)
          Text(
            'Qəbul olunduğun proqramlar və "Təcrübə" bölməsindəki xarici ölkələr burada görünəcək.',
            style: context.text.bodyMedium!.copyWith(color: context.look.muted),
          )
        else
          Wrap(
            spacing: 8,
            children: [for (final c in countries) Chip(avatar: Text(Content.all.places[c]?.flag ?? '🌍'), label: Text(c))],
          ),
      ],
    );
  }
}
