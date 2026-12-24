import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/chat.dart' show inPlace;
import '../data/config.dart';
import '../data/content.dart';
import '../data/dates.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../data/world.dart';
import '../theme.dart';
import 'common.dart';
import 'world_map.dart';

/// Colours of a picture. They don't follow the theme of the phone: others see them.
enum StoryLook {
  blue('Mavi', Color(0xFF003B95), Color(0xFF0B4DB3), Colors.white, Color(0xFFC9DCFA), Color(0xFFFFB700)),
  white('Ağ', Color(0xFFF7F8FA), Color(0xFFE3EAF4), Color(0xFF14252B), Color(0xFF52606B), Color(0xFF006CE4)),
  yellow('Sarı', Color(0xFFFFB700), Color(0xFFFFC533), Color(0xFF1A1A1A), Color(0xFF54410A), Color(0xFF003B95));

  const StoryLook(this.label, this.paper, this.shape, this.ink, this.soft, this.accent);
  final String label;
  final Color paper;

  /// The country behind the text.
  final Color shape;
  final Color ink;
  final Color soft;

  /// The one thing that stands out.
  final Color accent;
}

/// What one picture says.
class Story {
  const Story({
    required this.name,
    required this.headline,
    this.lead = '',
    this.big = '',
    this.text = '',
    this.facts = const [],
    this.country = '',
    this.countries = const [],
    this.program = '',
    this.deadline,
    this.link = siteUrl,
  });

  /// In the list of pictures to choose from.
  final String name;
  final String headline;

  /// Small, above the headline.
  final String lead;

  /// A number larger than everything.
  final String big;
  final String text;
  final List<String> facts;

  /// Drawn behind the text.
  final String country;

  /// Shown on a map of their own.
  final List<String> countries;
  final String program;
  final DateTime? deadline;

  /// Copied for the link sticker.
  final String link;

  /// Everything that can be said about an opening.
  static List<Story> about(Opportunity o, DateTime now) {
    final trip = formatRange(o.startDate, o.endDate);
    final place = o.place;
    final flag = o.isOnline ? '' : Content.all.places[o.country]?.flag ?? '';
    final facts = [if (place.isNotEmpty) '$flag $place'.trim(), if (trip.isNotEmpty) trip, if (o.fullyFunded) 'Xərclər tam qarşılanır'];
    final link = '$siteUrl/o/${o.id}';
    final days = o.startDate == null ? -1 : daysUntil(o.startDate!, now);
    final where = o.isOnline || o.country.isEmpty ? '' : inPlace(o.country);
    // The title of a local one is a call, "ASAN könüllüsü ol": odd after "Müraciət etdim".
    final what = Content.all.localPrograms.any((p) => p.name == o.program) ? o.program : o.title;
    return [
      if (daysUntil(o.deadline, now) >= 0)
        Story(
          name: 'Bu proqram var',
          lead: kinds[o.kind]!,
          headline: o.title,
          facts: facts,
          country: o.country,
          program: o.program,
          deadline: o.deadline,
          link: link,
        ),
      Story(
        name: 'Müraciət etdim',
        headline: 'Müraciət etdim',
        text: what,
        facts: facts.take(2).toList(),
        country: o.country,
        program: o.program,
        link: link,
      ),
      Story(
        name: 'Qəbul olundum',
        headline: 'Qəbul olundum!',
        text: what,
        facts: facts.take(2).toList(),
        country: o.country,
        program: o.program,
        link: link,
      ),
      if (days > 0 && where.isNotEmpty)
        Story(
          name: 'Gedirəm',
          big: '$days',
          headline: 'gün sonra $where${where.endsWith('a') ? 'yam' : 'yəm'}',
          text: o.title,
          facts: [trip],
          country: o.country,
          program: o.program,
          link: link,
        ),
    ];
  }

  /// The same about a local programme: people also get into one that has no opening here.
  static List<Story> aboutProgram(LocalProgram p, DateTime now) {
    const home = Opportunity.home;
    final country = p.online ? '' : home;
    final facts = [p.online ? 'Onlayn' : '${Content.all.places[home]?.flag ?? ''} ${p.city.isEmpty ? home : '${p.city}, $home'}'.trim()];
    final link = '$siteUrl/programs/${p.id}';
    return [
      if (p.accepts(now))
        Story(
          name: 'Bu proqram var',
          lead: kinds['volunteering']!,
          headline: p.name,
          text: p.tagline,
          facts: facts,
          country: country,
          program: p.name,
          deadline: p.deadline ?? DateTime(2099, 12, 31),
          link: link,
        ),
      for (final (name, headline) in const [('Müraciət etdim', 'Müraciət etdim'), ('Qəbul olundum', 'Qəbul olundum!')])
        Story(name: name, headline: headline, text: p.name, facts: facts, country: country, program: p.name, link: link),
    ];
  }
}

/// The picture itself, 360 × 640 before it is enlarged. Instagram covers the top and the bottom with
/// its own buttons, so nothing important is there.
class StoryPicture extends StatelessWidget {
  const StoryPicture(this.story, this.look, {super.key});
  final Story story;
  final StoryLook look;

  static const size = Size(360, 640);

  @override
  Widget build(BuildContext context) {
    final s = story;
    TextStyle style(double size, FontWeight weight, Color color, {double height = 1.2, double spacing = 0}) => TextStyle(
      fontFamily: 'Onest',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: spacing,
      decoration: TextDecoration.none,
    );
    final length = s.headline.length;
    final headline = s.big.isNotEmpty ? 30.0 : (length <= 16 ? 46.0 : (length <= 40 ? 36.0 : (length <= 70 ? 30.0 : 25.0)));
    final logo = programLogo(s.program);
    final world = World.loaded.value;
    final shape = world?.countries[codeOf(s.country) ?? ''];
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        size: size,
        child: ColoredBox(
          color: look.paper,
          child: Stack(
            children: [
              if (shape != null)
                Positioned(left: 40, top: 60, width: 380, height: 400, child: CustomPaint(painter: _CountryPainter([(shape, look.shape)], shape.box))),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 78, 28, 88),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset(look == StoryLook.blue ? 'assets/brand/logo-white.png' : 'assets/brand/logo-dark.png', height: 28),
                    if (s.countries.isNotEmpty && world != null)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _CountryPainter(
                                [for (final c in world.countries.values) (c, s.countries.map(codeOf).contains(c.code) ? look.accent : look.shape)],
                                _around([
                                  for (final c in [...s.countries, 'Azərbaycan']) ?world.countries[codeOf(c)],
                                ]),
                                border: look.paper,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    if (s.lead.isNotEmpty) ...[Text(s.lead, style: style(17, FontWeight.w600, look.soft)), const SizedBox(height: 8)],
                    if (s.big.isNotEmpty) Text(s.big, style: style(132, FontWeight.w700, look.accent, height: 0.95, spacing: -6)),
                    Text(
                      s.headline,
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: style(headline, FontWeight.w700, look.ink, height: 1.14, spacing: -0.6),
                    ),
                    if (s.text.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(s.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: style(18, FontWeight.w500, look.ink, height: 1.35)),
                    ],
                    if (s.facts.isNotEmpty) const SizedBox(height: 14),
                    for (final f in s.facts)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(f, style: style(16, FontWeight.w500, look.soft, height: 1.35)),
                      ),
                    if (s.deadline case final d?) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 9, 16, 9),
                        decoration: BoxDecoration(color: look.accent, borderRadius: BorderRadius.circular(12)),
                        child: Text(
                          d.year >= 2090 ? 'Daimi qəbul' : 'Son tarix ${d.day} ${monthName(d)}',
                          style: style(18, FontWeight.w700, look == StoryLook.blue ? const Color(0xFF1A1A1A) : Colors.white),
                        ),
                      ),
                    ],
                    const SizedBox(height: 30),
                    Row(
                      children: [
                        if (logo != null)
                          Container(
                            height: 44,
                            constraints: const BoxConstraints(maxWidth: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                            child: Image.asset(logo, fit: BoxFit.contain),
                          ),
                        const Spacer(),
                        Text('openlyapply.com', style: style(16, FontWeight.w600, look.ink)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A frame around all of them, never closer than a part of Europe.
  static (LatLng, LatLng) _around(List<Country> countries) {
    final boxes = [for (final c in countries) c.box];
    if (boxes.isEmpty) return const (LatLng(35, -5), LatLng(60, 52));
    return (
      LatLng(boxes.map((b) => b.$1.latitude).reduce(min) - 3, boxes.map((b) => b.$1.longitude).reduce(min) - 4),
      LatLng(boxes.map((b) => b.$2.latitude).reduce(max) + 3, boxes.map((b) => b.$2.longitude).reduce(max) + 4),
    );
  }
}

/// Countries drawn without a map around them, fitted into the space.
class _CountryPainter extends CustomPainter {
  _CountryPainter(this.countries, this.box, {this.border});
  final List<(Country, Color)> countries;
  final (LatLng, LatLng) box;
  final Color? border;

  static double _y(double latitude) => log(tan(pi / 4 + latitude.clamp(-84, 84) * pi / 360)) * 180 / pi;

  @override
  void paint(Canvas canvas, Size size) {
    final (a, b) = box;
    final (left, right, top, bottom) = (a.longitude, b.longitude, _y(b.latitude), _y(a.latitude));
    final scale = min(size.width / (right - left), size.height / (top - bottom));
    final shift = Offset((size.width - (right - left) * scale) / 2, (size.height - (top - bottom) * scale) / 2);
    canvas.clipRect(Offset.zero & size);
    for (final (country, color) in countries) {
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final part in countries.length == 1 ? country.shape : country.parts) {
        for (final ring in part) {
          path.addPolygon([for (final p in ring) Offset((p.longitude - left) * scale, (top - _y(p.latitude)) * scale) + shift], true);
        }
      }
      canvas.drawPath(path, Paint()..color = color);
      if (border != null) {
        canvas.drawPath(
          path,
          Paint()
            ..color = border!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CountryPainter old) => true;
}

/// Chooses what the picture says and its colour, and gives it to Instagram or anywhere else.
class StoryPage extends StatefulWidget {
  const StoryPage(this.stories, {super.key, this.first = 0});
  final List<Story> stories;
  final int first;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  final _picture = GlobalKey();
  late int _story = widget.first;
  StoryLook _look = StoryLook.blue;
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary = _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // 1080 × 1920, whatever the size of the preview.
      final image = await boundary.toImage(pixelRatio: 1080 / StoryPicture.size.width);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('${(await getTemporaryDirectory()).path}/openly-story.png');
      await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
      final link = widget.stories[_story].link;
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) showMessage(context, 'Link kopyalandı. Story-də Link stikerinə yapışdır.');
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')]));
    } on Exception catch (e) {
      debugPrint('$e');
      if (mounted) showMessage(context, 'Şəkil hazırlanmadı. Yenidən cəhd et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_story];
    return Scaffold(
      appBar: AppBar(title: const Text('Story hazırla')),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Center(
                child: Semantics(
                  image: true,
                  label: '${story.lead} ${story.big} ${story.headline} ${story.text}'.trim(),
                  excludeSemantics: true,
                  child: FittedBox(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: RepaintBoundary(
                        key: _picture,
                        child: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
                          child: StoryPicture(story, _look, key: ValueKey((_story, _look))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.stories.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  for (final (i, s) in widget.stories.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: Text(s.name), selected: i == _story, onSelected: (_) => setState(() => _story = i)),
                    ),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final look in StoryLook.values)
                Semantics(
                  selected: look == _look,
                  child: IconButton(
                    tooltip: look.label,
                    onPressed: () => setState(() => _look = look),
                    icon: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: look.paper,
                        shape: BoxShape.circle,
                        border: Border.all(color: look == _look ? context.colors.primary : context.colors.outline, width: look == _look ? 3 : 1),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SafeArea(
            minimum: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: EdgeInsets.fromLTRB(sideMargin(context), 6, sideMargin(context), 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                  label: Text(_busy ? 'Hazırlanır…' : 'Paylaş'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> shareOpening(BuildContext context, Opportunity o) {
  final until = o.alwaysOpen ? 'Daimi qəbul' : 'Son tarix: ${formatDate(o.deadline)}';
  return _shareAs(context, Story.about(o, StoreScope.read(context).now), title: o.title, text: '${o.title}\n$until\n$siteUrl/o/${o.id}');
}

Future<void> shareProgram(BuildContext context, LocalProgram p) =>
    _shareAs(context, Story.aboutProgram(p, StoreScope.read(context).now), title: p.name, text: '${p.name}\n${p.tagline}\n$siteUrl/programs/${p.id}');

/// A picture for a story, or a plain link.
Future<void> _shareAs(BuildContext context, List<Story> stories, {required String title, required String text}) async {
  final how = await showModalBottomSheet<String>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(Icons.auto_awesome_mosaic_rounded, color: context.colors.primary),
            title: Text('Story şəkli', style: context.text.titleSmall),
            subtitle: Text('Instagram, WhatsApp və Telegram üçün', style: context.text.bodySmall),
            onTap: () => Navigator.pop(context, 'story'),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(Icons.link_rounded, color: context.colors.primary),
            title: Text('Linki göndər', style: context.text.titleSmall),
            onTap: () => Navigator.pop(context, 'link'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (how == null || !context.mounted) return;
  if (how == 'story') return openPage<void>(context, StoryPage(stories));
  await SharePlus.instance.share(ShareParams(text: text, subject: title));
}

/// After good news: offers to tell others.
void offerStory(BuildContext context, Opportunity o, String status) {
  final (text, name) = switch (status) {
    'applied' => ('Uğurlar! Dostların da bilsin?', 'Müraciət etdim'),
    'accepted' => ('Təbriklər! Dostların da bilsin?', 'Qəbul olundum'),
    _ => ('', ''),
  };
  if (name.isEmpty) return;
  final stories = Story.about(o, StoreScope.read(context).now);
  final navigator = Navigator.of(context);
  showMessage(
    context,
    text,
    action: SnackBarAction(
      label: 'Story hazırla',
      onPressed: () => navigator.push(
        MaterialPageRoute<void>(builder: (_) => StoryPage(stories, first: stories.indexWhere((s) => s.name == name).clamp(0, stories.length - 1))),
      ),
    ),
  );
}
