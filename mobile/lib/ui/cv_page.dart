import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/filters.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'profile_page.dart';

/// A one-page volunteer CV made from the profile, also without internet.
class CvPage extends StatefulWidget {
  const CvPage({super.key});

  @override
  State<CvPage> createState() => _CvPageState();
}

class _CvPageState extends State<CvPage> {
  bool _busy = false;

  Future<void> _share(Profile p, List<CvPart> parts) async {
    setState(() => _busy = true);
    try {
      final bytes = await cvPdf(p, parts);
      final name = 'CV ${plain(p.fullName).replaceAll(RegExp('[^a-z0-9 ]'), '')}'.trim();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: ['$name.pdf'],
        ),
      );
    } on Exception {
      if (mounted) showMessage(context, 'PDF hazırlanmadı. Yenidən cəhd et.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = store.profile;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('CV-m')),
        body: const Center(
          child: EmptyNote(icon: Icons.badge_outlined, title: 'Profil hələ yüklənməyib'),
        ),
      );
    }
    final parts = cvParts(p, sortByDeadline(store.opportunities.where((o) => store.saved[o.id]?.status == 'accepted'), store.now));
    return Scaffold(
      appBar: AppBar(
        title: const Text('CV-m'),
        actions: [
          IconButton(tooltip: 'Profili redaktə et', icon: const Icon(Icons.edit_rounded), onPressed: () => openPage<void>(context, const ProfilePage())),
        ],
      ),
      body: PageList(
        children: [
          if (parts.length < 3) ...[
            Notice(
              'CV üçün məlumat azdır. Profildə təhsil, dillər, bacarıqlar və təcrübəni doldur.',
              color: context.look.soon,
              button: 'Profili doldur',
              onPressed: () => openPage<void>(context, const ProfilePage()),
            ),
            const SizedBox(height: 14),
          ],
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: context.look.band,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Avatar(url: p.avatarUrl, name: p.fullName, size: 64),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.fullName, style: context.text.titleLarge!.copyWith(color: Colors.white)),
                              if (p.headline.isNotEmpty) Text(p.headline, style: context.text.bodyMedium!.copyWith(color: Colors.white)),
                              const SizedBox(height: 4),
                              Text(cvContact(p).join('\n'), style: context.text.bodySmall!.copyWith(color: const Color(0xFFD6E6FF))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final part in parts) ...[
                        const SizedBox(height: 18),
                        Text(part.title, style: context.text.titleSmall!.copyWith(color: context.colors.primary)),
                        const Divider(height: 12),
                        for (final (title, text) in part.lines) ...[
                          if (title.isNotEmpty) Text(title, style: context.text.titleSmall),
                          if (text.isNotEmpty) Text(text, style: context.text.bodyMedium),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : () => _share(p, parts),
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: Text(_busy ? 'Hazırlanır…' : 'PDF kimi göndər və ya saxla'),
          ),
        ],
      ),
    );
  }
}

typedef CvPart = ({String title, List<(String, String)> lines});

List<String> cvContact(Profile p) => [
  p.email,
  if (p.country.isNotEmpty) p.country,
  if (p.birthYear != null) 'Doğum ili: ${p.birthYear}',
  if (p.linkedin.isNotEmpty) p.linkedin.replaceFirst(RegExp(r'^https?://(www\.)?'), ''),
];

List<CvPart> cvParts(Profile p, List<Opportunity> accepted) => [
  if (p.about.isNotEmpty) (title: 'Haqqımda', lines: [('', p.about)]),
  if (p.school.isNotEmpty || p.occupation.isNotEmpty)
    (title: 'Təhsil / məşğuliyyət', lines: [(p.school.isEmpty ? occupations[p.occupation] ?? '' : p.school, p.field)]),
  if (p.experiences.isNotEmpty)
    (
      title: 'Təcrübə',
      lines: [
        for (final e in [...p.experiences]..sort((a, b) => (b.year ?? 0) - (a.year ?? 0)))
          (e.title, [e.org, e.country, ?e.year?.toString()].where((s) => s.isNotEmpty).join(', ')),
      ],
    ),
  if (accepted.isNotEmpty)
    (
      title: 'Openly vasitəsilə qəbul olunduğum proqramlar',
      lines: [
        for (final o in accepted) (o.title, [o.program, kinds[o.kind]!, o.place].where((s) => s.isNotEmpty).join(', ')),
      ],
    ),
  if (p.languages.isNotEmpty) (title: 'Dillər', lines: [('', p.languages.map((l) => '${l.name}: ${languageLevels[l.level] ?? l.level}').join('\n'))]),
  if (p.skills.isNotEmpty) (title: 'Bacarıqlar', lines: [('', p.skills.join(', '))]),
  if (p.interests.isNotEmpty) (title: 'Maraq sahələri', lines: [('', p.interests.map((i) => topics[i] ?? i).join(', '))]),
];

/// The files of a CV are named after the person, as committees like it.
String cvName(Profile p) => '${p.fullName.isEmpty ? '' : '${p.fullName} '}CV.pdf';

/// A motivation letter as a plain page.
Future<Uint8List> letterPdf(String text) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Onest-Regular.ttf'));
  final document = pw.Document()
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(56),
        theme: pw.ThemeData.withFont(base: font),
        build: (_) => [
          for (final part in text.split('\n').where((p) => p.trim().isNotEmpty))
            pw.Paragraph(text: part.trim(), margin: const pw.EdgeInsets.only(bottom: 9), style: const pw.TextStyle(fontSize: 11, lineSpacing: 3.5)),
        ],
      ),
    );
  return document.save();
}

Future<Uint8List> cvPdf(Profile p, List<CvPart> parts) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Onest-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Onest-SemiBold.ttf'));
  final blue = PdfColor.fromInt(0xFF003B95);
  final document = pw.Document(title: 'CV: ${p.fullName}', author: p.fullName);
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(44),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (_) => [
        pw.Text(
          p.fullName,
          style: pw.TextStyle(fontSize: 24, font: bold, color: blue),
        ),
        if (p.headline.isNotEmpty) pw.Text(p.headline, style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 6),
        pw.Text(cvContact(p).join('   '), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        for (final part in parts) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            part.title,
            style: pw.TextStyle(fontSize: 12.5, font: bold, color: blue),
          ),
          pw.Divider(height: 8, thickness: 0.6, color: PdfColors.grey400),
          for (final (title, text) in part.lines) ...[
            if (title.isNotEmpty) pw.Text(title, style: pw.TextStyle(fontSize: 11, font: bold)),
            if (text.isNotEmpty)
              pw.Paragraph(text: text, margin: const pw.EdgeInsets.only(bottom: 5), style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 2.5)),
          ],
        ],
      ],
    ),
  );
  return document.save();
}
