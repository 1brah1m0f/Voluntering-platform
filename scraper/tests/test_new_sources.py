from datetime import date, timedelta
import json
from pathlib import Path
import unittest
from unittest.mock import MagicMock
from urllib.parse import parse_qs, urlsplit

from scraper.dates import date_range
from scraper.normalizer import OpportunityNormalizer
from scraper.sources.catalog import BY_ID
from scraper.sources.edumap import EdumapSource
from scraper.sources.esc import EscSource
from scraper.sources.euneighbours import CATEGORIES, EuNeighboursSource
from scraper.sources.html import SourceUnavailable, wildcard_blocked, wildcard_rules
from scraper.sources.salto import SaltoYouthSource

SOON = date.today() + timedelta(days=30)
PARTNERS = ', Partner Countries Neighbouring the EU <img title="Albania, Armenia, Azerbaijan, Georgia, Ukraine">'


def fixture(name, **values):
    text = (Path(__file__).with_name('fixtures') / name).read_text(encoding='utf-8')
    for key, value in values.items():
        text = text.replace('{{' + key + '}}', value)
    return text


class SaltoTests(unittest.TestCase):
    URL = 'https://www.salto-youth.net/tools/european-training-calendar/training/sample.101/'

    def detail(self, partners=PARTNERS):
        return SaltoYouthSource(request_delay=0).parse_detail(fixture('salto_detail.html', DEADLINE=SOON.strftime('%d %B %Y'), PARTNERS=partners), self.URL)

    def test_reads_structured_fields(self):
        item = self.detail()
        facts = item.facts
        self.assertEqual((facts['deadline'], facts['kind'], facts['country'], facts['city']), (SOON.isoformat(), 'training', 'Xorvatiya', 'Zagreb'))
        self.assertEqual((facts['start_date'], facts['end_date'], facts['costs']), ('2027-02-28', '2027-03-06', 'full'))
        self.assertEqual(facts['organizer'], 'Sample Agency (National Agency)')
        self.assertEqual(facts['eligibility'], 'eligible')
        result = OpportunityNormalizer().normalize(item)
        self.assertEqual(result.program, 'Erasmus+')
        self.assertIn('Mənbə: SALTO-Youth', result.description)
        self.assertNotIn('person@example.org', result.description)

    def test_programme_countries_only_is_rejected(self):
        self.assertEqual(self.detail(partners='').facts['eligibility'], 'excluded')
        self.assertEqual(self.detail(partners=', Other countries in the world <img title="Afghanistan, Brazil, Canada, Japan">').facts['eligibility'], 'excluded')

    def test_uses_site_filter_without_disallowed_parameters(self):
        source = SaltoYouthSource(request_delay=0)
        source._get = MagicMock(return_value=MagicMock(text=fixture('salto_listing.html')))
        self.assertEqual(len(source.listing_links()), 2)
        urls = [call.args[0] for call in source._get.call_args_list]
        self.assertEqual(len(urls), 4)
        self.assertEqual(parse_qs(urlsplit(urls[1]).query)['b_participating_countries'], ['country-77'])
        self.assertFalse(any(word in url for url in urls for word in ('b_offset', 'b_order', 'b_limit')))

    def test_known_calls_are_not_fetched_again(self):
        source = SaltoYouthSource(request_delay=0)
        source.known = {'salto:101'}
        source.listing_links = lambda: [self.URL, self.URL.replace('101', '102')]
        source._get = MagicMock(return_value=MagicMock(text=fixture('salto_detail.html', DEADLINE='1 May 2027', PARTNERS=PARTNERS), url=self.URL))
        self.assertEqual(len(source.fetch_opportunities(limit=1)), 1)
        self.assertEqual((source.skipped_known, source._get.call_count), (1, 1))

    def test_changed_layout_is_an_error_not_an_empty_result(self):
        with self.assertRaises(SourceUnavailable):
            SaltoYouthSource(request_delay=0).parse_detail('<h1>Title</h1><p>Something else</p>', self.URL)

    def test_date_ranges(self):
        self.assertEqual(date_range('10-15 May 2027'), ('2027-05-10', '2027-05-15'))
        self.assertEqual(date_range('30 December 2026 - 3 January 2027'), ('2026-12-30', '2027-01-03'))
        self.assertEqual(date_range('3 January 2027'), ('2027-01-03', '2027-01-03'))
        self.assertEqual(date_range('to be confirmed'), (None, None))


class EscTests(unittest.TestCase):
    def source(self, payload):
        source = EscSource(BY_ID['esc'], request_delay=0)
        source._get = MagicMock(return_value=MagicMock(json=lambda: json.loads(payload)))
        return source

    def test_keeps_only_open_dated_calls_that_list_azerbaijan(self):
        items = self.source(fixture('esc_search.json', ISO=SOON.isoformat())).fetch_opportunities()
        self.assertEqual([item.source_url for item in items], ['https://youth.europa.eu/solidarity/opportunity/501_en'])
        result = OpportunityNormalizer().normalize(items[0])
        self.assertEqual((result.kind, result.country, result.city, result.costs, result.deadline), ('volunteering', 'Litva', 'Vilnius', 'full', SOON.isoformat()))
        for unsafe in ('<p>', 'alert(1)', 'person@example.org'):
            self.assertNotIn(unsafe, result.description)

    def test_known_calls_are_skipped(self):
        source = self.source(fixture('esc_search.json', ISO=SOON.isoformat()))
        source.known = {'esc:501'}
        self.assertEqual(source.fetch_opportunities(), [])
        self.assertEqual(source.skipped_known, 1)

    def test_maintenance_answer_is_an_error(self):
        with self.assertRaisesRegex(SourceUnavailable, 'maintenance'):
            self.source('{"hits": {"hits": [{"_index": "eyp_content", "_source": {"title": "Article"}}]}}').fetch_opportunities()


class EuNeighboursTests(unittest.TestCase):
    def detail(self, country='Azerbaijan', body='The school invites young people from Azerbaijan to three days of learning.'):
        html = fixture('euneighbours_detail.html', DEADLINE=SOON.strftime('%B %d, %Y'), COUNTRY=country, BODY=body)
        return EuNeighboursSource(BY_ID['euneighbours'], request_delay=0).parse_detail(html, 'https://euneighbourseast.eu/opportunities/sample/')

    def test_reads_closing_date_country_and_type(self):
        item = self.detail()
        self.assertEqual((item.facts['deadline'], item.facts['kind'], item.facts['country']), (SOON.isoformat(), 'training', 'Azərbaycan'))
        self.assertEqual((item.facts['eligibility'], item.facts['for_youth']), ('eligible', True))
        self.assertNotIn('Another call', item.raw_text)

    def test_site_header_and_related_calls_do_not_prove_eligibility(self):
        self.assertEqual(self.detail(country='Georgia', body='For young people in Georgia.').facts['eligibility'], 'excluded')
        self.assertEqual(self.detail(body='For young people interested in learning.').facts['eligibility'], 'review')

    def test_reads_category_pages_only(self):
        source = EuNeighboursSource(BY_ID['euneighbours'], request_delay=0)
        source._get = MagicMock(return_value=MagicMock(text='<a href="/opportunities/a/">A</a><a href="/az/opportunities/b/">B</a><a href="/news/c/">C</a>'))
        self.assertEqual(source.listing_links(), ['https://euneighbourseast.eu/opportunities/a/'])
        self.assertEqual(source._get.call_count, len(CATEGORIES))


class EdumapTests(unittest.TestCase):
    def test_skips_closed_and_external_cards(self):
        source = EdumapSource(BY_ID['edumap'], request_delay=0)
        self.assertEqual(source.detail_links(fixture('edumap_listing.html')), ['https://edumap.az/numune-konullu-proqrami'])

    def test_reads_details_without_site_notices(self):
        source = EdumapSource(BY_ID['edumap'], request_delay=0)
        item = source.parse_detail(fixture('edumap_detail.html', DEADLINE=SOON.strftime('%d.%m.%Y')), 'https://edumap.az/numune-konullu-proqrami')
        self.assertEqual((item.facts['deadline'], item.facts['organizer'], item.facts['city']), (SOON.isoformat(), 'Nümunə Təşkilatı', 'Bakı'))
        self.assertIn('forms.example.org', item.facts['excerpt'])
        self.assertNotIn('Ödəniş', item.raw_text)
        self.assertNotIn('CV', item.raw_text)


class RobotsTests(unittest.TestCase):
    def test_wildcard_rules_are_respected(self):
        rules = wildcard_rules('User-agent: *\nDisallow: /*?*b_offset*\nDisallow: */page/\nDisallow: /private/\nAllow: /open/*.html$\nDisallow: /open/*\n\nUser-agent: other\nDisallow: /*')
        for url, blocked in [('/browse/?x=1&b_offset=10', True), ('/browse/?b_browse=1', False), ('/opportunities/page/2/', True), ('/opportunities/a/', False), ('/open/a.html', False), ('/open/a.pdf', True)]:
            self.assertEqual(wildcard_blocked(rules, 'https://example.org' + url), blocked, url)


if __name__ == '__main__':
    unittest.main()
