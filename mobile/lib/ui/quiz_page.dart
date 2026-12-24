import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/config.dart';
import '../data/content.dart';
import '../data/quiz.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'opportunity_card.dart';
import 'story.dart';

const quizTitle = 'Sən hansı könüllüsən?';

/// Colour and icon of a type of volunteer.
(Color, IconData) volunteerLook(String id) => switch (id) {
  'explorer' => (const Color(0xFFB84604), Icons.explore_rounded),
  'maker' => (const Color(0xFF00702E), Icons.construction_rounded),
  'learner' => (const Color(0xFF0060CC), Icons.auto_stories_rounded),
  'leader' => (const Color(0xFF6A3AC2), Icons.campaign_rounded),
  _ => (const Color(0xFF00707F), Icons.laptop_mac_rounded),
};

/// Five questions, one at a time; the last answer shows the type, openings for it and a picture to share.
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late final _store = StoreScope.read(context);
  late VolunteerType? _type = Content.all.volunteers.where((t) => t.id == _store.volunteer).firstOrNull;
  List<int> _answers = [];

  void _answer(int n) {
    HapticFeedback.selectionClick();
    final answers = [..._answers, n];
    if (answers.length < Content.all.questions.length) return setState(() => _answers = answers);
    final type = volunteerType(answers);
    _store.volunteer = type.id;
    setState(() {
      _answers = answers;
      _type = type;
    });
  }

  void _again() => setState(() {
    _type = null;
    _answers = [];
  });

  @override
  Widget build(BuildContext context) {
    final type = _type;
    return PopScope(
      canPop: type != null || _answers.isEmpty,
      onPopInvokedWithResult: (done, _) {
        if (!done) setState(() => _answers = _answers.sublist(0, _answers.length - 1));
      },
      child: Scaffold(
        appBar: AppBar(title: const Text(quizTitle)),
        body: type == null ? _question(context) : _Result(type, onAgain: _again),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final all = Content.all.questions;
    final n = _answers.length;
    // The types stand in another order in each question.
    final order = [for (var i = 0; i < 5; i++) (i * 2 + n * 3 + 1) % 5];
    return PageList(
      children: [
        Semantics(
          label: '${all.length} sualdan ${n + 1}-ci',
          excludeSemantics: true,
          child: Row(
            children: [
              for (var i = 0; i < all.length; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 6,
                    margin: EdgeInsets.only(right: i == all.length - 1 ? 0 : 5),
                    decoration: BoxDecoration(color: i <= n ? context.colors.primary : context.look.line, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Text(all[n].question, style: context.text.headlineSmall),
        const SizedBox(height: 20),
        for (final i in order)
          Padding(
            key: ValueKey((n, i)),
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              onTap: () => _answer(i),
              child: Text(all[n].answers[i], style: context.text.titleSmall),
            ),
          ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.type, {required this.onAgain});
  final VolunteerType type;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final (color, icon) = volunteerLook(type.id);
    final fits = openingsFor(type, store.opportunities.where(store.isOpen), store.now);
    final place = fits.where((o) => !o.isOnline && o.country.isNotEmpty).firstOrNull?.country ?? '';
    final interests = store.profile?.interests;
    final missing = interests == null ? const <String>[] : type.topics.where((t) => !interests.contains(t)).toList();
    return PageList(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 44, color: Colors.white),
                const SizedBox(height: 18),
                Text('Sən', style: context.text.titleMedium!.copyWith(color: Colors.white)),
                Text(type.name, style: context.text.headlineSmall!.copyWith(fontSize: 38, height: 1.15, color: Colors.white)),
                const SizedBox(height: 6),
                Text(type.line, style: context.text.titleMedium!.copyWith(color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(type.text, style: context.text.bodyLarge),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => openPage<void>(
            context,
            StoryPage([
              Story(
                name: quizTitle,
                lead: 'Mən hansı könüllüyəm?',
                headline: type.name,
                text: type.line,
                facts: [if (place.isNotEmpty) 'Mənim yerim: $place', 'Bəs sən? Testi keç.'],
                country: place,
                link: '$siteUrl/test',
              ),
            ]),
          ),
          icon: const Icon(Icons.ios_share_rounded, size: 20),
          label: const Text('Story-də paylaş'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: onAgain, child: const Text('Yenidən keç')),
        if (missing.isNotEmpty) ...[
          const SizedBox(height: 16),
          Notice(
            'Bu tipin mövzularını maraqlarına əlavə etsən, yeni fürsətlər buna görə seçiləcək.',
            icon: Icons.interests_rounded,
            button: 'Maraqlarıma əlavə et',
            onPressed: () => attempt(context, () async {
              await store.updateProfile({
                'interests': [...interests!, ...missing],
              });
              if (context.mounted) showMessage(context, 'Maraqların yeniləndi');
            }),
          ),
        ],
        if (fits.isNotEmpty) ...[Heading(fits.length == 1 ? 'Sənə uyğun fürsət' : 'Sənə uyğun fürsətlər'), OpeningGroup(fits.take(3).toList())],
      ],
    );
  }
}

/// On the first page until the test is taken.
class QuizCard extends StatelessWidget {
  const QuizCard({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: context.look.band,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openPage<void>(context, const QuizPage()),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(quizTitle, style: context.text.titleLarge!.copyWith(color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('5 sual, 1 dəqiqə. Nəticəni story-də paylaş.', style: context.text.bodySmall!.copyWith(color: const Color(0xFFDCE8FB))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}
