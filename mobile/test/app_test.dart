import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openly/data/backend.dart';
import 'package:openly/data/content.dart';
import 'package:openly/data/documents.dart';
import 'package:openly/data/model.dart';
import 'package:openly/data/person.dart';
import 'package:openly/data/section.dart';
import 'package:openly/ui/cv_page.dart';
import 'package:openly/ui/opportunity_card.dart';
import 'package:openly/ui/story.dart';
import 'package:openly/ui/world_map.dart';

import 'fakes.dart';
import 'helpers.dart';

void main() {
  testWidgets('lists, searches and filters', (tester) async {
    await open(tester);
    await tester.tab('Fürsətlər');
    expect(find.text('4 açıq fürsət'), findsOneWidget);
    // One heading for the two that close on the same day.
    expect(find.text('3 gün qalıb').hitTestable(), findsOneWidget);
    await tester.touch(find.text('Gənclər mübadiləsi  1'));
    expect(find.byType(OpeningRow).hitTestable(), findsOneWidget);
    await tester.touch(find.widgetWithText(FilterChip, 'Gənclər mübadiləsi'));
    await tester.touch(find.byTooltip('Sırala: Son tarixə görə'));
    await tester.touch(find.text('Əvvəl yenilər'));
    expect(find.textContaining('26 dekabr, 3 gün qalıb'), findsWidgets);
    await tester.touch(find.byTooltip('Sırala: Əvvəl yenilər'));
    await tester.touch(find.text('Son tarixə görə'));

    await tester.enterText(find.byType(TextField), 'gurcustan');
    await tester.pumpAndSettle();
    expect(find.byType(OpeningRow), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Filtrləri təmizlə'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);

    await tester.touch(find.byTooltip('Filtrlər'));
    await tester.touch(find.widgetWithText(ChoiceChip, 'Gürcüstan'));
    await tester.touch(find.text('1 nəticəyə bax'));
    expect(find.byType(OpeningRow), findsOneWidget);
    await tester.touch(find.widgetWithText(InputChip, 'Gürcüstan'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);
  });

  testWidgets('keeps a search and opens it from the first page', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Fürsətlər');
    await tester.enterText(find.byType(TextField), 'gurcustan');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Axtarışı saxla'));
    await tester.touch(find.text('Saxla'));
    expect(s.backend.tables[Section.searches]!.single['params'], 'q=gurcustan');
    await tester.touch(find.byTooltip('Axtarışı sil'));
    await tester.tab('Ana səhifə');
    await tester.scrollTo(find.text('gurcustan'));
    await tester.touch(find.text('gurcustan'));
    expect(find.text('1 nəticə'), findsOneWidget);
  });

  testWidgets('saves by pulling a card, and takes it back the same way', (tester) async {
    final s = await open(tester);
    await tester.tab('Fürsətlər');
    final card = find.text('Ekologiya üzrə gənclər mübadiləsi').hitTestable();
    await tester.drag(card, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(s.store.saved.keys, ['b']);
    expect(card, findsOneWidget);
    await tester.drag(card, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(s.store.saved, isEmpty);
  });

  testWidgets('the first page: days, the list, the map and the search', (tester) async {
    final s = await open(tester);
    // The first day something closes on is open.
    expect(find.bySemanticsLabel(RegExp('^26 dekabr 2026')).hitTestable(), findsOneWidget);
    expect(find.text('Ekologiya üzrə gənclər mübadiləsi').hitTestable(), findsOneWidget);
    await tester.touch(find.bySemanticsLabel('28 dekabr 2026, heç nə bağlanmır'));
    await tester.touch(find.text('28 dekabr: heç nə bağlanmır. Növbəti: 30 dekabr.'));
    expect(find.text('BMT Könüllüləri: tərcümə və redaktə').hitTestable(), findsOneWidget);
    await s.store.save('a');
    await tester.pumpAndSettle();
    // The next step is ticked right here.
    await tester.touch(find.text('CV hazırdır'));
    expect(s.store.saved['a']!.checklist, ['cv']);
    expect(find.text('Motivasiya məktubu yazılıb'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.touch(find.bySemanticsLabel('Fürsətlərdə axtar'));
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tab('Ana səhifə');
    await tester.scrollTo(find.text('Xəritədə axtar'));
    await tester.touch(find.text('Xəritədə axtar'));
    await tester.touch(find.textContaining(', 1 fürsət').hitTestable().first);
    expect(find.byType(OpeningRow).hitTestable(), findsOneWidget);
  });

  testWidgets('a far first deadline is brought into the row of days', (tester) async {
    await open(tester, backend: FakeBackend(openings: [row('z', 'Uzaq fürsət', '2027-01-15')]));
    expect(find.text('15').hitTestable(), findsOneWidget);
    expect(find.text('Uzaq fürsət').hitTestable(), findsOneWidget);
  });

  testWidgets('the map: countries, cards and kinds', (tester) async {
    await open(tester);
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Xəritə'));
    Finder pin(String country) => find.byWidgetPredicate((w) => w is CountryPin && w.country == country);
    await tester.touch(pin('İtaliya'));
    expect(find.text('İtaliya, 1 fürsət').hitTestable(), findsOneWidget);
    expect(tester.widget<CountryPin>(pin('İtaliya')).chosen, isTrue);
    await tester.touch(find.widgetWithText(ChoiceChip, 'Könüllülük'));
    expect(find.byType(CountryPin), findsOneWidget);
    await tester.touch(find.byTooltip('Yaxınlaşdır'));
    await tester.touch(find.byTooltip('Bütün xəritə'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chat recommends, answers without an account, and keeps the conversation', (tester) async {
    final s = await open(tester);
    await tester.tab('AI çat');
    // Something is recommended before anything is asked.
    expect(find.byType(OpportunityCard).hitTestable(), findsOneWidget);
    Future<void> ask(String question) async {
      await tester.enterText(find.byType(TextField).hitTestable(), question);
      await tester.pumpAndSettle();
      await tester.touch(find.byTooltip('Göndər'));
    }

    await ask('Onlayn nə var?');
    expect(find.textContaining('BMT Könüllüləri'), findsWidgets);
    expect(find.text('Cavab fürsətlər siyahısından hazırlanıb'), findsOneWidget);
    expect(s.backend.calls.where((c) => c.startsWith('ai')), isEmpty);
    await ask('Viza üçün nə lazımdır?');
    await tester.touch(find.text('Viza və sənədlər: səfərə necə hazırlaşmalı'));
    expect(find.text('Rəsmi mənbələr'), findsNothing);
    await tester.back();
    await ask('İtaliyada nə var?');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').hitTestable());
    expect(find.text('Rəsmi səhifədə müraciət et'), findsOneWidget);
    await tester.back();
    expect(s.store.kept('chat'), hasLength(6));
    await tester.touch(find.byTooltip('Söhbəti təmizlə'));
    await tester.touch(find.text('Sil'));
    expect(find.text('Birlikdə proqram tapaq'), findsOneWidget);
  });

  testWidgets('what has no template goes to the AI, and the list helps out when it can not', (tester) async {
    final backend = signedIn()
      ..answers['chat'] = {
        'answer': 'Vegetarian yeməyi təşkilatçıdan soruş.',
        'opportunity_ids': ['b'],
        'follow_up': ['Wi-Fi olacaq?'],
      };
    await open(tester, backend: backend);
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').hitTestable());
    await tester.scrollTo(find.text('Bu fürsət haqqında soruş'));
    await tester.touch(find.text('Bu fürsət haqqında soruş'));
    await tester.touch(find.text('Yaş həddi var?'));
    expect(find.textContaining('18 və yuxarı'), findsOneWidget);
    expect(backend.asks, isEmpty);
    await tester.enterText(find.byType(TextField).hitTestable(), 'Vegetarian yemək olacaq?');
    await tester.pumpAndSettle();
    await tester.touch(find.byTooltip('Göndər'));
    expect(find.text('Vegetarian yeməyi təşkilatçıdan soruş.'), findsOneWidget);
    expect(find.text('Bu gün 6 AI cavabı qalıb'), findsOneWidget);
    expect(backend.asks.last['opportunityId'], 'a');
    backend.aiError = const AppError('x', code: 'daily_limit');
    await tester.touch(find.text('Wi-Fi olacaq?'));
    expect(find.textContaining('Bu günkü AI limiti bitib'), findsOneWidget);
  });

  testWidgets('the test leads to a type, its openings and a story', (tester) async {
    final s = await open(tester);
    await tester.scrollTo(find.text('Sən hansı könüllüsən?'));
    await tester.touch(find.text('Sən hansı könüllüsən?'));
    for (final answer in ['Kiməsə real kömək edirəm', 'Səssizcə işi bitirən', 'Düzəltdiyim bir şeylə', 'Nəticəsiz iclaslar', 'Səhnədə danışanda']) {
      await tester.touch(find.text(answer));
    }
    expect(find.text('Qurucu'), findsOneWidget);
    expect(s.store.volunteer, 'maker');
    await tester.touch(find.text('Story-də paylaş'));
    expect(find.byType(StoryPicture), findsOneWidget);
    await tester.back();
    await tester.scrollTo(find.text('Yay məktəbi üçün könüllü koordinator'));
    expect(find.text('Yay məktəbi üçün könüllü koordinator'), findsOneWidget);
    await tester.back();
    // Taken once, it leaves the first page.
    expect(find.text('Sən hansı könüllüsən?').hitTestable(), findsNothing);
  });

  testWidgets('offers a story when the application is sent', (tester) async {
    final s = await open(tester);
    await s.store.save('a');
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').hitTestable());
    await tester.touch(find.widgetWithText(ChoiceChip, 'Qəbul olunub'));
    await tester.touch(find.text('Story hazırla'));
    expect(find.text('Qəbul olundum!'), findsOneWidget);
    await tester.touch(find.widgetWithText(ChoiceChip, 'Gedirəm'));
    expect(find.text('gün sonra İtaliyadayam'), findsOneWidget);
    await tester.touch(find.byTooltip('Sarı'));
    expect(tester.widget<StoryPicture>(find.byType(StoryPicture)).look, StoryLook.yellow);
  });

  testWidgets('keeps documents and takes them for an application', (tester) async {
    final s = await open(tester, backend: signedIn());
    s.store.shelve((shelf) => shelf.add(DocKind.passport, 'Pasport.pdf', Uint8List(2048)));
    s.store.shelve((shelf) => shelf.add(DocKind.cv, 'Aysel CV.pdf', Uint8List(2048)));
    await s.store.change(const Change.put(Section.letters, 'a', {'content': 'Dear team'}));
    await tester.menu('Sənədlərim');
    expect(find.text('Götürmək üçün seç'), findsOneWidget);
    await tester.touch(find.text('Pasport.pdf, 2 KB'));
    expect(s.phone.viewed, ['Pasport.pdf']);
    await tester.touch(find.byTooltip('Əməliyyatlar: Pasport.pdf'));
    await tester.touch(find.text('Adını dəyiş'));
    await tester.enterText(find.byType(TextField), 'Aysel pasport');
    await tester.touch(find.text('Saxla'));
    expect(find.text('Aysel pasport.pdf, 2 KB'), findsOneWidget);
    await tester.back();
    // For an application everything is chosen, with the letter written for it.
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu').hitTestable());
    await tester.scrollTo(find.text('Sənədləri götür'));
    expect(find.text('2 sənəd hazırdır'), findsOneWidget);
    await tester.touch(find.text('Sənədləri götür'));
    expect(find.text('3 sənədi götür'), findsOneWidget);
    await tester.touch(find.byType(Checkbox).first);
    expect(find.text('2 sənədi götür'), findsOneWidget);
  });

  testWidgets('deletes the account only after the word is typed', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.menu('Parametrlər');
    await tester.scrollTo(find.text('Hesabı sil'));
    await tester.touch(find.text('Hesabı sil'));
    await tester.touch(find.text('Hesabımı sil'));
    expect(s.backend.calls, isNot(contains('delete account')));
    await tester.enterText(find.byType(TextField).hitTestable(), 'SİL');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Hesabımı sil'));
    expect(s.backend.calls, contains('delete account'));
    expect(s.store.signedIn, isFalse);
    await tester.top();
    expect(find.text('Hesabına daxil ol'), findsOneWidget);
  });

  testWidgets('saves, asks for reminders once, and tracks the application', (tester) async {
    final s = await open(tester);
    await tester.tab('Fürsətlər');
    await tester.touch(find.byTooltip('Siyahıma əlavə et').first);
    expect(s.reminders.asked, 1);
    expect(s.store.saved, hasLength(1));
    await tester.tab('Siyahım');
    expect(find.text('Hamısı 1'), findsOneWidget);
    expect(find.textContaining('yalnız bu telefondadır'), findsOneWidget);
    await tester.touch(find.byTooltip('Statusu dəyiş'));
    await tester.touch(find.text('Müraciət edilib').last);
    expect(s.store.saved.values.single.status, 'applied');
  });

  testWidgets('opens the details, ticks a step and keeps a note', (tester) async {
    final s = await open(tester);
    await s.store.save('a');
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    expect(find.text('Son tarix 26 dekabr 2026, şənbə'), findsOneWidget);
    expect(find.text('Proqram 9 gün çəkir'), findsOneWidget);
    expect(find.text('Rəsmi səhifədə müraciət et'), findsOneWidget);
    await tester.touch(find.text('CV hazırdır'));
    expect(s.store.saved['a']!.checklist, ['cv']);
    await tester.enterText(find.byType(TextField).hitTestable(), 'Motivasiya məktubu');
    await tester.back();
    expect(s.store.saved['a']!.note, 'Motivasiya məktubu');
  });

  testWidgets('asks a question under an opening', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    await tester.scrollTo(find.text('Sual ver'));
    await tester.touch(find.text('Sual ver'));
    await tester.enterText(find.byType(TextField).at(0), 'Yaş limiti var?');
    await tester.enterText(find.byType(TextField).at(1), 'Mən 17 yaşındayam.');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Göndər'));
    expect(s.backend.asked.single['scope'], 'opportunity:a');
    expect(find.text('Yaş limiti var?'), findsOneWidget);
  });

  testWidgets('writes a letter by hand and with the assistant', (tester) async {
    final backend = signedIn()
      ..answers['questions'] = {
        'questions': [
          {'question': 'Niyə bu təlim?', 'why': 'Motivasiya'},
        ],
      }
      ..answers['draft'] = {
        'draft': 'Dear organisers',
        'tips': ['Yoxla'],
        'missing_info': <String>[],
      };
    final s = await open(tester, backend: backend);
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Rəqəmsal gənclər işi üzrə təlim kursu'));
    await tester.scrollTo(find.text('Motivasiya məktubu'));
    await tester.touch(find.text('Motivasiya məktubu'));
    await tester.touch(find.text('Sualları hazırla'));
    await tester.enterText(find.byType(TextField), 'Çünki...');
    await tester.touch(find.text('Qaralama hazırla'));
    expect(find.text('Dear organisers'), findsOneWidget);
    await tester.back();
    expect(s.backend.row(Section.letters, 'a')!['content'], 'Dear organisers');
  });

  testWidgets('signs in, and says why it did not work', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    final submit = find.widgetWithText(FilledButton, 'Daxil ol');
    await tester.touch(submit);
    expect(find.text('E-poçt ünvanı düzgün görünmür.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'sehv-sifre');
    await tester.touch(submit);
    expect(find.text('E-poçt və ya şifrə yanlışdır.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'dogru-sifre');
    await tester.touch(submit);
    await tester.top();
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
    await tester.menu('Parametrlər');
    await tester.scrollTo(find.text('Hesabdan çıx'));
    await tester.touch(find.text('Hesabdan çıx'));
    expect(s.store.signedIn, isFalse);
  });

  testWidgets('signs in with Google, and says when it was not finished', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    await tester.touch(find.text('Google ilə davam et'));
    expect(s.backend.calls, contains('google'));
    s.backend.failGoogle();
    await tester.pumpAndSettle();
    expect(find.text('Google ilə giriş tamamlanmadı. Yenidən cəhd et.'), findsOneWidget);
    s.backend.switchUser('u1');
    await tester.pumpAndSettle();
    await tester.top();
    expect(find.text('Aysel Məmmədova'), findsOneWidget);
  });

  testWidgets('a new account waits for the e-mail', (tester) async {
    final s = await open(tester);
    await tester.tab('Menyu');
    await tester.touch(find.text('Daxil ol və ya hesab yarat'));
    await tester.touch(find.text('Hesab yarat'));
    await tester.enterText(find.byType(TextFormField).at(0), 'Aysel Məmmədova');
    await tester.enterText(find.byType(TextFormField).at(1), 'aysel@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'dogru-sifre');
    await tester.touch(find.text('Qeydiyyatdan keç'));
    expect(s.backend.calls, contains('signUp aysel@example.com'));
    expect(find.text('E-poçtunu təsdiqlə'), findsOneWidget);
  });

  testWidgets('fills in the profile part by part and makes a CV', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.tab('Menyu');
    await tester.touch(find.text('Aysel Məmmədova'));
    await tester.touch(find.text('Növbəti: Maraqlarını seç'));
    await tester.touch(find.widgetWithText(FilterChip, 'Ekologiya'));
    await tester.touch(find.text('Yadda saxla'));
    expect(s.store.profile!.interests, ['environment']);
    expect(find.text('Ekologiya'), findsOneWidget);
    Future<void> edit(String part) async {
      await tester.scrollTo(find.byTooltip('$part: dəyiş'));
      await tester.touch(find.byTooltip('$part: dəyiş'));
    }

    await edit('Haqqımda');
    await tester.enterText(find.byType(TextField).last, 'Könüllüyəm');
    await tester.touch(find.text('Yadda saxla'));
    expect(s.store.profile!.about, 'Könüllüyəm');
    await edit('Dillər və bacarıqlar');
    await tester.touch(find.text('Komanda işi'));
    await tester.touch(find.text('Yadda saxla'));
    expect(s.store.profile!.skills, ['Komanda işi']);
    await edit('Axtardığım proqramlar');
    await tester.touch(find.widgetWithText(FilterChip, 'Təlim kursu'));
    expect(s.store.profile!.wantedKinds, ['training']);
    // The other answers are still there.
    expect(s.store.profile!.skills, ['Komanda işi']);
    await tester.back();
    await tester.scrollTo(find.text('Nailiyyətlərim'));
    expect(find.text('Nailiyyətlərim'), findsOneWidget);
    await tester.back();
    await tester.menu('CV-m');
    expect(find.text('PDF kimi göndər və ya saxla'), findsOneWidget);
    final p = Profile({
      'full_name': 'Aysel Məmmədova',
      'about': 'Könüllü. ' * 200,
      'prefs': {
        'skills': ['Liderlik'],
      },
    });
    final pdf = await tester.runAsync(() => cvPdf(p, cvParts(p, const [])));
    expect(String.fromCharCodes(pdf!.take(5)), '%PDF-');
  });

  testWidgets('writes, pins and deletes notes', (tester) async {
    final s = await open(tester);
    await tester.menu('Qeydlərim');
    await tester.touch(find.text('Yeni qeyd'));
    await tester.enterText(find.byType(TextField), 'Pasport üçün ASAN-a get');
    await tester.pumpAndSettle();
    await tester.touch(find.text('Yadda saxla'));
    await tester.touch(find.byTooltip('Sanc'));
    expect(s.store.notes.single.pinned, isTrue);
    await tester.touch(find.text('Pasport üçün ASAN-a get'));
    await tester.touch(find.byTooltip('Qeydi sil'));
    await tester.touch(find.text('Sil'));
    expect(s.store.notes, isEmpty);
  });

  testWidgets('a programme without a deadline says so, and what it asks for', (tester) async {
    await open(tester, backend: FakeBackend(openings: [...sampleRows, alwaysOpenRow]));
    await tester.tab('Fürsətlər');
    await tester.touch(find.text('Azərbaycanda  2'));
    await tester.scrollTo(find.text('Daimi qəbul: istənilən vaxt müraciət et'));
    await tester.touch(find.text('Nümunə könüllüsü ol'));
    expect(find.text('Son tarix yoxdur, istənilən vaxt müraciət edə bilərsən'), findsOneWidget);
    expect(find.textContaining('2099'), findsNothing);
    expect(find.textContaining('Adətən'), findsNothing);
    await tester.scrollTo(find.text('Minimum şərtlər'));
    await tester.scrollTo(find.text('Azərbaycan vətəndaşı'));
    // Among the facts at the top, and among the requirements.
    expect(find.text('14–35 yaş'), findsNWidgets(2));
    await tester.scrollTo(find.text('Motivasiya məktubu'));
    expect(find.text('Son tarixi təqvimə əlavə et'), findsNothing);
  });

  testWidgets('lists the local programmes with their requirements', (tester) async {
    await open(tester);
    await tester.menu('Yerli proqramlar');
    final programs = Content.all.localPrograms;
    expect(find.text('Hamısı  ${programs.length}'), findsOneWidget);
    // Every row begins at the same edge.
    final names = find.byWidgetPredicate((w) => w is Text && programs.any((p) => p.name == w.data));
    expect({for (var i = 0; i < names.evaluate().length; i++) tester.getTopLeft(names.at(i)).dx}, hasLength(1));
    // One that may take nobody now, and one that surely takes nobody, have pages of their own.
    for (final (status, says) in [('check', 'Qəbulu əvvəlcə dəqiqləşdir'), ('closed', 'Qəbul hazırda bağlıdır')]) {
      final p = programs.firstWhere((p) => p.status == status && !LocalProgram.isPortal(p.url));
      await tester.scrollTo(find.text(p.name));
      await tester.touch(find.text(p.name));
      expect(find.text(says), findsOneWidget);
      await tester.touch(find.byTooltip('Paylaş'));
      await tester.touch(find.text('Story şəkli'));
      expect(find.byType(StoryPicture), findsWidgets);
      await tester.back();
      await tester.scrollTo(find.text('Minimum şərtlər'));
      await tester.scrollTo(find.text('Rəsmi səhifəsinə bax'));
      expect(find.text('Rəsmi səhifəsinə bax'), findsOneWidget);
      await tester.back();
    }
  });

  testWidgets('shows the calendar, guides, programmes and the community', (tester) async {
    final s = await open(tester, backend: signedIn());
    await tester.menu('Təqvim');
    expect(find.text('Dekabr 2026'), findsOneWidget);
    await tester.touch(find.byTooltip('Növbəti ay'));
    expect(find.text('Yanvar 2027'), findsOneWidget);
    await tester.back();
    await tester.menu('Bələdçilər və proqramlar');
    await tester.touch(find.text('Seçiləcək motivasiya məktubu necə yazılır'));
    await tester.scrollTo(find.text('Rəsmi mənbələr'));
    await tester.ensureVisible(find.text('Rəsmi mənbələr'));
    await tester.pumpAndSettle();
    expect(s.store.readGuides, ['motivation-letter']);
    await tester.back();
    await tester.back();
    await tester.menu('İcma');
    expect(find.text('Leyla Əliyeva'), findsOneWidget);
    await tester.touch(find.text('İzlə').first);
    // Following needs an own community profile first.
    expect(find.text('İcma profili'), findsOneWidget);
    await tester.touch(find.text('Yadda saxla'));
    expect(s.backend.calls, contains('publish'));
  });

  testWidgets('without internet: a retry on a new phone, the kept list on a used one', (tester) async {
    final backend = FakeBackend()..offline = true;
    await open(tester, backend: backend);
    await tester.tab('Fürsətlər');
    expect(find.text('Fürsətlər yüklənmədi'), findsOneWidget);
    backend.offline = false;
    await tester.touch(find.text('Yenidən cəhd et'));
    expect(find.text('4 açıq fürsət'), findsOneWidget);
    backend.offline = true;
    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('Yenilənmədi'), findsOneWidget);
    expect(find.byType(OpeningRow), findsWidgets);
  });

  // An overflow fails a widget test by itself, so walking through the pages is the check.
  for (final (name, size, scale) in [('small phone with large text', smallPhone, 1.6), ('tablet', tablet, 1.0), ('phone', phone, 1.3)]) {
    testWidgets('fits a $name', (tester) async {
      final backend = signedIn({
        'interests': ['digital'],
        'avatar_url': '',
        'prefs': {
          'languages': [
            {'name': 'İngilis', 'level': 'B2'},
          ],
          'skills': ['Komanda işi'],
          'experiences': [
            {'title': 'Yay düşərgəsi', 'org': 'Test', 'country': 'Gürcüstan', 'year': 2025},
          ],
        },
      });
      final s = await open(tester, size: size, textScale: scale, backend: backend);
      await s.store.save('a');
      await s.store.change(
        const Change.update(Section.saved, 'a', {'status': 'accepted', 'note': 'Uzun bir qeyd, iki sətrə də keçə bilər, çünki sənədlər çoxdur'}),
      );
      await s.store.addNote('Bir qeyd', 'pink');
      await tester.pumpAndSettle();
      Future<void> scrollThrough() async {
        for (var i = 0; i < 4; i++) {
          await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -500));
          await tester.pumpAndSettle();
        }
      }

      for (final tab in ['Ana səhifə', 'AI çat', 'Siyahım', 'Menyu', 'Fürsətlər']) {
        await tester.tab(tab);
        if (tab != 'Fürsətlər') await scrollThrough();
      }
      await tester.touch(find.byType(OpeningRow).hitTestable().first);
      await scrollThrough();
      await tester.back();
      for (final page in [
        'Yerli proqramlar',
        'Xəritə',
        'Təqvim',
        'Bələdçilər və proqramlar',
        'Sən hansı könüllüsən?',
        'İcma',
        'Sənədlərim',
        'Məktub və yoxlama',
        'CV-m',
        'Qeydlərim',
        'Parametrlər',
      ]) {
        // From the top of the menu.
        await tester.tab('Menyu');
        await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await tester.menu(page);
        if (page != 'Xəritə') await scrollThrough();
        await tester.back();
      }
      await tester.tab('Ana səhifə');
      await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.touch(find.byTooltip('Profil'));
      for (final part in ['Haqqımda', 'Maraqlarım', 'Əsas məlumat', 'Dillər və bacarıqlar', 'Təcrübə', 'Axtardığım proqramlar']) {
        await tester.scrollTo(find.byTooltip('$part: dəyiş'));
        await tester.touch(find.byTooltip('$part: dəyiş'));
        await scrollThrough();
        await tester.back();
      }
      await scrollThrough();
      await tester.back();
      await tester.tab('AI çat');
      await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.scrollTo(find.text('Mənə nə uyğundur?'));
      await tester.touch(find.text('Mənə nə uyğundur?'));
      expect(tester.takeException(), isNull);
    });
  }

  test('every logo is in the app', () {
    for (final name in ['Erasmus+', 'SALTO-Youth', 'UN Volunteers', 'JINR', 'EPFL', 'IFRC']) {
      expect(programLogo(name), isNotNull, reason: name);
    }
    expect(programLogo('Pivotal Research'), isNull);
  });
}
