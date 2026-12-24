import json
import unittest
from datetime import date

from scraper.local_programs import FILE, OPEN_ENDED, describe, plan, problems, to_row

TODAY = date(2026, 12, 24)


def program(**over):
    return {
        'id': 'numune', 'name': 'Nümunə Könüllüləri', 'organizer': 'Nümunə təşkilat', 'status': 'rolling', 'deadline': None,
        'season': None, 'title': 'Nümunə könüllüsü ol', 'tagline': 'Parkda ağacəkmə', 'about': 'Könüllülər ağac əkir.',
        'requirements': ['14–35 yaş', 'Azərbaycan vətəndaşı'], 'documents': ['CV'], 'steps': ['Forma', 'Müsahibə'], 'benefits': [], 'note': None,
        'city': 'Bakı', 'regions': None, 'online': False, 'start_date': None, 'end_date': None, 'costs': 'unknown',
        'interests': ['environment'], 'url': 'https://example.az/konullu', 'info_url': None, **over,
    }


def data(*programs):
    return {'checked': '2026-12-24', 'programs': list(programs)}


def row(**over):
    return {'id': 'r1', 'published': True, **to_row(program(), '2026-12-24'), **over}


class LocalPrograms(unittest.TestCase):
    def test_the_file_is_right(self):
        self.assertEqual(problems(json.loads(FILE.read_text(encoding='utf-8'))), [])

    def test_the_text_has_the_requirements_as_a_list(self):
        self.assertEqual(describe(program(), '2026-12-24').split('\n\n'), [
            'Könüllülər ağac əkir.', 'Minimum şərtlər:\n• 14–35 yaş\n• Azərbaycan vətəndaşı', 'Sənədlər:\n• CV',
            'Seçim mərhələləri:\n1. Forma\n2. Müsahibə', 'Məlumat 24 dekabr 2026 tarixində yoxlanılıb.',
        ])
        self.assertIn('\n\nYaş həddi yazılmayıb.\n\nMəlumat', describe(program(note='Yaş həddi yazılmayıb.'), '2026-12-24'))

    def test_mistakes_are_named(self):
        self.assertTrue(problems(data(program(), program())))
        for wrong in ({'status': 'open'}, {'deadline': '2027-01-10'}, {'requirements': []}, {'url': 'http://example.az'},
                      {'interests': ['parks']}, {'steps': ['bir\niki']}, {'id': 'Nümunə'}, {'name': 'x' * 61},
                      {'status': 'closed'}, {'season': 'Payızda'}):
            self.assertEqual(len(problems(data(program(**wrong)))), 1, wrong)

    def test_a_programme_gets_one_opening(self):
        insert, update, close = plan(data(program()), [], TODAY)
        self.assertEqual([(r['title'], r['deadline'], r['published'], r['country']) for r in insert], [('Nümunə könüllüsü ol', OPEN_ENDED, True, 'Azərbaycan')])
        self.assertEqual((update, close), ([], []))
        # The second run finds it and leaves it alone.
        self.assertEqual(plan(data(program()), [row()], TODAY), ([], [], []))

    def test_only_what_changed_is_written(self):
        insert, update, close = plan(data(program(status='open', deadline='2027-01-10')), [row()], TODAY)
        self.assertEqual((insert, update, close), ([], [('r1', {'deadline': '2027-01-10'})], []))

    def test_a_draft_of_the_same_page_is_published(self):
        self.assertEqual(plan(data(program()), [row(published=False)], TODAY)[1], [('r1', {'published': True})])

    def test_a_programme_that_stops_is_closed(self):
        self.assertEqual(plan(data(program(status='closed')), [row()], TODAY), ([], [], ['r1']))
        self.assertEqual(plan(data(program(status='check')), [row()], TODAY), ([], [], ['r1']))
        self.assertEqual(plan(data(program(status='open', deadline='2026-12-20')), [row()], TODAY), ([], [], ['r1']))
        # Closed already, and never there.
        self.assertEqual(plan(data(program(status='closed')), [row(deadline='2026-12-23')], TODAY), ([], [], []))

    def test_a_new_round_is_a_new_opening(self):
        insert, update, _ = plan(data(program(status='open', deadline='2027-03-01')), [row(deadline='2026-11-01')], TODAY)
        self.assertEqual((len(insert), update), (1, []))

    def test_other_openings_are_left_alone(self):
        self.assertEqual(plan(data(program(status='closed')), [row(url='https://example.org/other')], TODAY), ([], [], []))


if __name__ == '__main__':
    unittest.main()
