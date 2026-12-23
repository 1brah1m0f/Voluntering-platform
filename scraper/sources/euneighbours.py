"""EU NEIGHBOURS east: official EU opportunities tagged by country, type and closing date.

robots.txt forbids /page/, feeds and country filters, so only the first page of each
relevant category is read; categories list the newest calls first.
"""
import re
from urllib.parse import urlsplit

from bs4 import BeautifulSoup, Comment, NavigableString

from .html import HtmlSource, SourceUnavailable
from ..dates import stated_deadline
from ..eligibility import AZ, GROUP, azerbaijan_eligibility
from ..models import ScrapedRawItem
from ..publish import clean_text

CATEGORIES = {
    'volunteer-work': 'volunteering', 'exchange': 'youth_exchange', 'trip': 'youth_exchange', 'training': 'training',
    'events': 'seminar', 'online-courses': 'online', 'internships-traineeships': 'other', 'competitions': 'other',
}
YOUTH = re.compile(r'\b(?:youth|young|students?|volunteers?|graduates?|teenagers?)\b', re.I)
END = re.compile(r'^(?:most read|related)$', re.I)


class EuNeighboursSource(HtmlSource):
    def listing_links(self):
        links = []
        for category in CATEGORIES:
            html = self._get(f'https://euneighbourseast.eu/opportunity_category/{category}/').text
            links.extend(link for link in self.detail_links(html) if link not in links)
        return links

    def parse_detail(self, html, url):
        soup = BeautifulSoup(html, 'html.parser')
        heading = soup.select_one('h1')
        if heading is None:
            raise SourceUnavailable('No opportunity title')
        body, meta, countries, types = [], [], [], []
        in_meta = False
        # Read from the title to the ‘Most read’/‘Related’ boxes: the site header and
        # those boxes also mention Azerbaijan.
        for element in soup.select('script, style, noscript'):
            element.decompose()
        for element in heading.next_elements:
            if isinstance(element, NavigableString):
                if in_meta and not isinstance(element, Comment):
                    meta.append(str(element))
                continue
            text = ' '.join(element.get_text(' ', strip=True).split())
            if element.name in ('h2', 'h3', 'h4'):
                if END.match(text):
                    break
                in_meta = in_meta or text.casefold() == 'closing date'
            elif in_meta and element.name == 'a':
                path = urlsplit(element.get('href') or '').path
                if '/country/' in path:
                    countries.append(text)
                elif '/opportunity_category/' in path:
                    types.append(path.rstrip('/').rsplit('/', 1)[-1])
            elif not in_meta and text and (element.name == 'p' or element.name == 'li' and not element.find('p')):
                body.append(text)
        if not in_meta:
            raise SourceUnavailable('Closing date block not found; layout may have changed')
        title = heading.get_text(' ', strip=True)
        text = '\n'.join(body)
        tagged = 'azerbaijan' in [country.casefold() for country in countries]
        status, _ = azerbaijan_eligibility(text)
        named = re.search(AZ, title + '\n' + text, re.I) or GROUP.search(title + '\n' + text)
        if status == 'excluded' or (countries and not tagged):
            eligibility, proof = 'excluded', None
        elif tagged and named:
            eligibility, proof = 'eligible', 'Elan “Azerbaijan” ölkəsi ilə işarələnib və mətndə Azərbaycan/Şərq Tərəfdaşlığı var'
        else:
            eligibility, proof = 'review', None
        kind = next((CATEGORIES[slug] for slug in types if slug in CATEGORIES), 'other')
        online = kind == 'online' or bool(re.search(r'\b(?:held online|online (?:course|session|event|activity|training)|webinar)\b', title + ' ' + text, re.I))
        facts = {
            'deadline': stated_deadline(' '.join(' '.join(meta).split())), 'kind': kind, 'is_online': online,
            'country': '' if online else 'Azərbaycan' if len(set(countries)) == 1 and tagged else 'Beynəlxalq', 'city': '',
            'start_date': None, 'end_date': None, 'organizer': '', 'costs': 'unknown',
            'eligibility': eligibility, 'eligibility_proof': proof, 'excerpt': clean_text(' '.join(body), 400),
            'for_youth': bool(YOUTH.search(title + ' ' + text)),
        }
        return ScrapedRawItem(source_name=self.name, source_url=url, raw_title=title, raw_html='', raw_text=text,
                              source_scope='global', source_program=self.spec['program'], facts=facts)
