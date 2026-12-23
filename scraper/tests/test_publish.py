from datetime import date, timedelta
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import MagicMock, patch

from scraper import run
from scraper.db import DatabaseClient
from scraper.models import ScrapedRawItem
from scraper.normalizer import OpportunityNormalizer
from scraper.publish import clean_text, draft_reason, safe_url, title_key, url_key
from scraper.sources.catalog import BY_ID
from scraper.sources.html import SourceUnavailable

TODAY = date.today()


def call(number=1, days=30, source='esc', **facts):
    deadline = (TODAY + timedelta(days=days)).isoformat()
    base = {'deadline': deadline, 'kind': 'volunteering', 'country': 'Litva', 'eligibility': 'eligible', 'eligibility_proof': 'AZ siyahıdadır',
            'excerpt': 'Kiçik gənclər mərkəzində uydurma emalatxanaların keçirilməsinə kömək.'}
    return ScrapedRawItem(source_name=source, source_url=f'https://youth.europa.eu/solidarity/opportunity/{number}_en', raw_title=f'Sample volunteering call {number}',
                          raw_html='', raw_text='Text', source_program='European Solidarity Corps', facts={**base, **facts})


class RuleTests(unittest.TestCase):
    def reason(self, raw, entry=None, eligibility='eligible'):
        return draft_reason(OpportunityNormalizer().normalize(raw), raw, entry or BY_ID['esc'], eligibility, TODAY)

    def test_complete_item_from_trusted_source_passes(self):
        self.assertIsNone(self.reason(call()))

    def test_each_missing_condition_keeps_a_draft(self):
        self.assertIn('etibarlı', self.reason(call(), {**BY_ID['esc'], 'trusted': False}))
        self.assertIn('uyğunluğu', self.reason(call(), eligibility='review'))
        self.assertIn('uyğunluğu', self.reason(call(eligibility_proof=None)))
        self.assertIn('gələcəkdə', self.reason(call(days=0)))
        self.assertIn('bir ildən', self.reason(call(days=900)))
        self.assertIn('təsvir', self.reason(call(excerpt='qısa')))
        self.assertIn('Gənclər', self.reason(call(for_youth=False)))
        foreign = call()
        foreign.source_url = 'https://evil.example/solidarity/opportunity/1_en'
        self.assertIn('rəsmi', self.reason(foreign))

    def test_only_verified_official_sources_are_trusted(self):
        self.assertEqual({entry_id for entry_id, entry in BY_ID.items() if entry.get('trusted')}, {'salto', 'esc', 'euneighbours'})

    def test_untrusted_text_and_links(self):
        self.assertEqual(clean_text('<b>Hi</b> &lt;script&gt;x()&lt;/script&gt; a@b.az +994 50 123 45 67 there\u202e', 100), 'Hi there')
        self.assertLessEqual(len(clean_text('word ' * 500, 160)), 160)
        self.assertTrue(safe_url('https://example.org/a?b=1'))
        for url in ['http://example.org', 'javascript:alert(1)', 'https://user:pw@example.org', 'https://example.org/"x', 'https://localhost/', 'https://example.org:8443/', None]:
            self.assertIsNone(safe_url(url), url)

    def test_same_call_has_the_same_key(self):
        self.assertEqual(url_key('https://www.salto-youth.net/tools/european-training-calendar/training/old-name.15/'), url_key('https://salto-youth.net/tools/european-training-calendar/training/new-name.15'))
        self.assertEqual(url_key('https://youth.europa.eu/solidarity/placement/7_fr'), url_key('https://youth.europa.eu/solidarity/opportunity/7_en'))
        self.assertEqual(title_key('A  Call!', '2099-01-01'), title_key('a call', '2099-01-01'))


class PipelineTests(unittest.TestCase):
    def run_pipeline(self, items, *flags, rows=(), env=None, others=None, insert=True, fails=None):
        source = MagicMock(skipped_known=0)
        source.fetch_opportunities.return_value = items
        db = MagicMock()
        db.open_rows.return_value = list(rows)
        db.exists_by_url.return_value = False
        db.insert_opportunity.return_value = insert
        db.days_since_new_row.return_value = 9
        catalog = [dict(BY_ID['esc'])] + [dict(BY_ID[name]) for name in others or {}]
        sources = {'esc': lambda: source, **(others or {})}
        with tempfile.TemporaryDirectory() as directory, patch.object(run, 'current_dir', directory), patch.dict(run.SOURCES, sources), \
                patch.object(run, 'source_catalog', return_value=catalog), patch.object(run, 'DatabaseClient', return_value=db), \
                patch.dict(os.environ, {'AUTO_PUBLISH': '', 'AUTO_PUBLISH_MAX': '', 'GITHUB_STEP_SUMMARY': str(Path(directory) / 'step.md'), **(env or {})}), \
                patch('sys.argv', ['scrape.py', *flags]):
            if fails:
                with self.assertRaisesRegex(SystemExit, fails):
                    run.main()
            else:
                run.main()
            output = Path(directory) / 'output'
            inserted = [c.args[0] for c in db.insert_opportunity.call_args_list]
            return inserted, json.loads((output / 'summary.json').read_text()), (Path(directory) / 'step.md').read_text()

    def test_default_is_draft_only(self):
        inserted, summary, report = self.run_pipeline([call()])
        self.assertEqual([o.published for o in inserted], [False])
        self.assertEqual((summary['published'], summary['drafts'], summary['auto_publish']), (0, 1, False))
        self.assertIn('AUTO&#95;PUBLISH', report)

    def test_flag_and_environment_publish(self):
        for flags, env in [(['--publish'], {}), ([], {'AUTO_PUBLISH': 'true'})]:
            inserted, summary, _ = self.run_pipeline([call()], *flags, env=env)
            self.assertEqual([o.published for o in inserted], [True])
            self.assertEqual(summary['published'], 1)
        inserted, _, _ = self.run_pipeline([call()], '--no-publish', env={'AUTO_PUBLISH': 'true'})
        self.assertFalse(inserted[0].published)

    def test_cap_defers_the_latest_deadlines(self):
        inserted, summary, _ = self.run_pipeline([call(1, 50), call(2, 10), call(3, 20)], '--publish', '--max-publish', '2')
        self.assertEqual([o.url.rsplit('/', 1)[1] for o in inserted], ['2_en', '3_en'])
        self.assertEqual((summary['published'], summary['deferred'], summary['drafts']), (2, 1, 0))

    def test_existing_rows_are_duplicates(self):
        deadline = (TODAY + timedelta(days=30)).isoformat()
        rows = [{'url': 'https://youth.europa.eu/solidarity/placement/1_fr', 'title': 'x', 'deadline': deadline},
                {'url': 'https://other.example/a', 'title': 'Sample volunteering call 2', 'deadline': deadline}]
        inserted, summary, _ = self.run_pipeline([call(1), call(2)], '--publish', rows=rows)
        self.assertEqual((inserted, summary['duplicate']), ([], 2))

    def test_one_failing_source_does_not_stop_the_rest(self):
        broken = MagicMock()
        broken.fetch_opportunities.side_effect = SourceUnavailable('blocked')
        inserted, _, report = self.run_pipeline([call()], others={'edumap': lambda: broken})
        self.assertEqual(len(inserted), 1)
        self.assertIn('| edumap | unavailable |', report)
        self.assertIn('blocked', report)

    def test_reading_pages_without_adding_anything_is_visible(self):
        _, _, report = self.run_pipeline([call(eligibility='review', eligibility_proof=None)])
        self.assertIn('Diqqət', report)
        self.assertIn('9 gün', report)

    def test_unwritten_items_fail_the_job(self):
        _, summary, _ = self.run_pipeline([call()], insert=False, fails='could not be written')
        self.assertEqual((summary['failed'], summary['inserted']), (1, 0))

    def test_report_escapes_scraped_titles(self):
        item = call()
        item.raw_title = 'Call | <img src=x> [link](https://x.example) @someone'
        report = self.run_pipeline([item])[2]
        self.assertNotIn('<img', report)
        self.assertNotIn('[link]', report)


class DatabaseTests(unittest.TestCase):
    def test_unanswered_duplicate_check_is_not_a_no(self):
        db = DatabaseClient(supabase_url='', service_role_key='')
        db.client = MagicMock()
        db.client.table.side_effect = RuntimeError('offline')
        with self.assertRaises(RuntimeError):
            db.exists_by_url('https://example.org')
        with self.assertRaises(RuntimeError):
            db.open_rows()
        self.assertFalse(db.insert_opportunity(OpportunityNormalizer().normalize(call())))


if __name__ == '__main__':
    unittest.main()
