import json
import os
import unittest
from datetime import date
from types import SimpleNamespace
from unittest.mock import patch

import requests

from scraper import local_watch as w
from scraper.sources.html import SourceUnavailable
from scraper.tests.test_local_programs import program as numune

TODAY = date(2026, 12, 27)


def program(**over):
    return numune(**{'aka': [], **over})


def closed(**over):
    return program(status='closed', season='Payızda', **over)


class Page:
    """Answers as HtmlSource does, without a network."""

    def __init__(self, pages):
        self.pages = pages

    def _get(self, url):
        answer = self.pages[url]
        if isinstance(answer, int):
            raise requests.HTTPError(response=SimpleNamespace(status_code=answer))
        if isinstance(answer, Exception):
            raise answer
        return SimpleNamespace(text=answer[1], url=answer[0]) if isinstance(answer, tuple) else SimpleNamespace(text=answer, url=url)


class Listing(Page):
    spec = {'name': 'Portal', 'url': 'https://portal.az/', 'portal': True}

    def listing_links(self):
        return list(self.pages)

    def parse_detail(self, html, url):
        title, _, text = html.partition('\n')
        return SimpleNamespace(raw_title=title, raw_text=text, facts={})


class Watch(unittest.TestCase):
    programs = [
        closed(id='yarat', name='YARAT Könüllüləri'), program(id='asan', name='ASAN könüllüləri', url='https://asan.az'),
        program(id='ttkf', name='ASAN TTKF könüllüləri', status='check', url='https://ttkf.az'),
        program(id='kel', name='Kəlbəcər Könüllüləri', status='open', deadline='2026-12-31', url='https://kel.az'),
        closed(id='iz', name='“İz Qoy” könüllüləri', url='https://iz.az'),
    ]

    def test_a_headline_finds_its_programme(self):
        for title, expected in {
            'YARAT Müasir İncəsənət Məkanı Art könüllülük proqramına müraciətləri qəbul edir!': 'yarat',
            '"Kəlbəcər Könüllüləri" qrupuna qəbulun başlandı': 'kel', 'KƏLBƏCƏRİN KÖNÜLLÜLƏRİ': 'kel',
            'ASAN TTKF könüllülük proqramına qoşul!': 'ttkf', 'ASAN könüllü Proqramı': 'asan', '“İZ QOY” Könüllülük Proqramı': 'iz',
        }.items():
            self.assertEqual((w.program_of(title, self.programs) or {}).get('id'), expected, title)
        self.assertIsNone(w.program_of('Könüllü qəbulu başladı!', self.programs))

    def judged(self, title, text):
        found = w.judge_call(title, 'https://portal.az/x', text, self.programs, TODAY)
        return found and (found.kind, found.title, found.detail)

    def test_calls_are_told_apart(self):
        self.assertEqual(self.judged('Park könüllüsü ol', 'Son tarix: 10 yanvar 2027'), ('new', 'Park könüllüsü ol', 'son tarix 2027-01-10'))
        self.assertEqual(self.judged('Park könüllüsü ol', 'Forma ilə.'), ('new', 'Park könüllüsü ol', 'son tarix yazılmayıb'))
        self.assertEqual(self.judged('YARAT könüllü axtarır', 'Son tarix: 10.01.2027'), ('again', 'YARAT Könüllüləri', 'son tarix 2027-01-10'))
        self.assertEqual(self.judged('Kəlbəcər könüllüləri', 'Son tarix: 5 yanvar 2027'), ('date', 'Kəlbəcər Könüllüləri', 'səhifədə 2027-01-05, bizdə 2026-12-31'))
        # Known already, over, or old.
        self.assertIsNone(self.judged('Kəlbəcər könüllüləri', 'Son tarix: 31 dekabr 2026'))
        self.assertIsNone(self.judged('ASAN könüllü proqramı', 'Son tarix: 5 yanvar 2027'))
        self.assertIsNone(self.judged('ASAN TTKF könüllülük', 'Forma ilə.'))
        self.assertIsNone(self.judged('Park könüllüsü ol', 'Son tarix: 10 dekabr 2026'))
        self.assertIsNone(self.judged('Sərgidə könüllü ol', 'Dərc tarixi: 27 oktyabr 2026. Sərgi 04.11.2026'))
        self.assertIsNotNone(self.judged('Sərgidə könüllü ol', 'Dərc tarixi: 20 dekabr 2026'))

    def test_dates_of_a_page(self):
        self.assertEqual(w.dates_in('2026-12-25, 5.1.2027, 7 dekabr 2026, 99.99.2026, 31 fevral 2026'), [date(2026, 12, 25), date(2027, 1, 5), date(2026, 12, 7)])

    def test_the_pages_of_the_programmes(self):
        form = 'https://docs.google.com/forms/d/e/1/viewform'
        programs = [
            program(name='Form', url=form), program(name='Gone', url='https://gone.az'), program(name='Fine', url='https://fine.az'),
            program(name='Refused', url='https://no.az'), program(name='Over', status='open', deadline='2026-12-26', url='https://over.az'),
            closed(name='Back', url='https://back.az'), closed(name='Away', url='https://away.az'),
        ]
        page = Page({form: ('https://docs.google.com/forms/d/e/1/closedform', ''), 'https://gone.az': 404, 'https://fine.az': '<p>Son tarix: 1 may 2026</p>',
                     'https://no.az': SourceUnavailable('Disallowed by robots.txt'), 'https://back.az': '<p>Son tarix: 1 may 2027</p>', 'https://away.az': 404})
        notes = []
        found = w.watch_programs(programs, [], TODAY, notes, lambda url: page)
        self.assertEqual([(f.kind, f.title) for f in found], [('ended', 'Form'), ('ended', 'Gone'), ('ended', 'Over'), ('again', 'Back')])
        self.assertEqual([n[0] for n in notes], ['Refused', 'Away'])

    def test_another_last_day_is_said_until_it_is_reviewed(self):
        programs = [program(status='open', deadline='2027-01-15', url='https://a.az/1')]
        page = Page({'https://a.az/1': '<p>Son tarix: 10 yanvar 2027</p>'})
        self.assertEqual([f.kind for f in w.watch_programs(programs, [], TODAY, [], lambda url: page)], ['date'])
        self.assertEqual(w.watch_programs(programs, ['https://a.az/1'], TODAY, [], lambda url: page), [])

    def test_known_and_reviewed_links_are_not_opened(self):
        pages = {'https://kel.az': 'x', 'https://portal.az/seen': 'x', 'https://portal.az/new': 'Park könüllüsü ol\nSon tarix: 10 yanvar 2027', 'https://portal.az/no': 403}
        notes = []
        found = w.watch_calls(self.programs, ['https://portal.az/seen/'], TODAY, notes, [Listing(pages)])
        self.assertEqual([f.url for f in found], ['https://portal.az/new'])
        self.assertEqual(len(notes), 1)

    def test_internships_and_reports_are_left_out(self):
        pages = {'https://portal.az/1': 'Bank təcrübə proqramı\nKönüllü də ola bilər.', 'https://portal.az/2': 'Könüllülər üçün növbəti təlim\nKeçirildi.'}
        self.assertEqual([f.url for f in w.watch_calls([], [], TODAY, [], [Listing(pages)])], ['https://portal.az/2'])
        news = Listing(pages)
        news.spec = {'name': 'Xəbərlər', 'url': 'https://portal.az/'}
        self.assertEqual(w.watch_calls([], [], TODAY, [], [news]), [])

    def test_an_old_date_by_the_headline_counts(self):
        page = '<h1>Park könüllü qəbulu elan edir</h1><i>{}</i><p>Forma ilə, saytdakı bölmədən. Hər kəs üçün açıqdır, tələbələr də ola bilər.</p><ul><li>Başqa xəbər 26 dekabr 2026</li></ul>'
        title = 'Park könüllü qəbulu elan edir'
        self.assertEqual(w.posted(page.format('23 Noyabr 2021 16:31'), title), date(2021, 11, 23))
        self.assertIsNone(w.posted(page.format(''), 'Başqa başlıq'))
        for day, count in (('23 Noyabr 2021 16:31', 0), ('20 Dekabr 2026', 1)):
            listing = Listing({'https://portal.az/1': page.format(day)})
            listing.parse_detail = lambda html, url: SimpleNamespace(raw_title=title, raw_text='Forma ilə, saytdakı bölmədən.', facts={})
            self.assertEqual(len(w.watch_calls([], [], TODAY, [], [listing])), count, day)

    def test_the_issue_is_one_and_speaks_only_of_news(self):
        first, second = w.Finding('new', 'A --> [b](x) @all', 'https://a.az/1', 'x'), w.Finding('new', 'B', 'https://a.az/2', 'x')
        body = w.with_mark(w.as_markdown([first], [], TODAY), [first])
        self.assertEqual(w.seen_before(body), {first.key})
        self.assertNotIn('@all', body)
        calls = []

        def call(method, url, **kwargs):
            calls.append((method, url.partition('?')[0], kwargs.get('json')))
            issues = [{'title': w.TITLE, 'number': 7, 'body': body, 'html_url': 'u'}] if listed else []
            return SimpleNamespace(raise_for_status=lambda: None, json=lambda: issues if method == 'GET' else {'html_url': 'u'})

        with patch.dict(os.environ, {'GITHUB_TOKEN': 't', 'GITHUB_REPOSITORY': 'o/r'}):
            listed = False
            w.update_issue([], 'x', 'api', call)
            self.assertEqual([c[0] for c in calls], ['GET'])
            w.update_issue([first], 'x', 'api', call)
            self.assertEqual(calls[-1][:2], ('POST', 'api/issues'))
            listed = True
            calls.clear()
            w.update_issue([first], 'x', 'api', call)
            self.assertEqual([c[0] for c in calls], ['GET', 'PATCH'])
            w.update_issue([first, second], 'x', 'api', call)
            self.assertEqual(calls[-1][1], 'api/issues/7/comments')
            self.assertNotIn('a.az/1', calls[-1][2]['body'])

    def test_the_reviewed_list_is_links(self):
        reviewed = json.loads(w.REVIEWED.read_text(encoding='utf-8'))
        self.assertTrue(all(w.safe_url(u) for u in reviewed))
        self.assertEqual(len(reviewed), len(set(reviewed)))


if __name__ == '__main__':
    unittest.main()
