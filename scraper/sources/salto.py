"""SALTO European Training Calendar: calls whose participant list includes Azerbaijan.

robots.txt forbids paging and sorting parameters (b_offset, b_order, b_limit). The site's own
search filters are allowed, so we ask for ‘participants from Azerbaijan’ in three deadline windows.
"""
from datetime import date, timedelta
import re
from urllib.parse import urlencode

from bs4 import BeautifulSoup, Comment

from .catalog import BY_ID
from .html import HtmlSource, SourceUnavailable
from ..countries import country_name
from ..dates import date_range, stated_deadline
from ..eligibility import AZ, azerbaijan_eligibility
from ..models import ScrapedRawItem
from ..publish import clean_text

WINDOWS = (0, 21, 45)  # days from today; each search page shows the 10 nearest deadlines
KINDS = [('e-learning', 'online'), ('training course', 'training'), ('study visit', 'training'), ('seminar', 'seminar'), ('partnership', 'seminar'), ('conference', 'seminar')]


class SaltoYouthSource(HtmlSource):
    name = 'salto'

    def __init__(self, spec=None, request_delay=1.0):
        super().__init__(spec or BY_ID['salto'], request_delay=request_delay)

    def azerbaijan_option(self, html):
        """The site's own value for Azerbaijan in the ‘For participants from’ filter."""
        for option in BeautifulSoup(html, 'html.parser').select('select[name^="b_participating_countries"] option'):
            if option.get_text(strip=True).casefold() == 'azerbaijan':
                return option.get('value')
        return None

    def listing_links(self):
        html = self._get(self.spec['url']).text
        option = self.azerbaijan_option(html)
        if not option:
            print('[salto] Country filter not found; using the first listing page only')
            return self.detail_links(html)
        links = []
        for days in WINDOWS:
            after = date.today() + timedelta(days=days)
            query = urlencode({'b_participating_countries': option, 'b_browse': 1, 'b_application_deadline_after_day': after.day,
                               'b_application_deadline_after_month': after.month, 'b_application_deadline_after_year': after.year})
            found = self.detail_links(self._get(f"{self.spec['url']}?{query}").text)
            links.extend(link for link in found if link not in links)
        return links

    def parse_detail(self, html, url):
        soup = BeautifulSoup(html, 'html.parser')
        heading = soup.select_one('h1')
        if heading is None:
            raise SourceUnavailable('No training title')
        title = heading.get_text(' ', strip=True)
        for element in soup.select('script, style, nav, form'):
            element.decompose()
        # Country groups carry their member list in an info icon's tooltip.
        for icon in soup.select('[title], img[alt], [aria-label]'):
            members = icon.get('title') or icon.get('alt') or icon.get('aria-label') or ''
            if members.count(',') >= 3 and re.search(r'Austria|Albania|Afghanistan|Armenia', members, re.I):
                icon.insert_after(f' ({members}) ')
        lines = [' '.join(text.split()) for text in heading.find_all_next(string=True) if not isinstance(text, Comment)]
        lines = [line for line in lines if line and line != title]
        text = '\n'.join(lines)
        if 'participants' not in text:
            raise SourceUnavailable('Training overview not found; layout may have changed')

        kind_text = lines[0].casefold() if lines else ''
        kind = next((value for key, value in KINDS if key in kind_text), 'training')
        when = next((line for line in lines[:8] if '|' in line and re.search(r'\d{4}', line)), '')
        dates, _, venue = when.partition('|')
        start, end = date_range(dates)
        city, _, country = venue.strip().rpartition(',')
        online = kind == 'online' or bool(re.match(r'(?:online|zoom)\b', venue.strip(), re.I))
        summary = lines[lines.index(when) + 1] if when in lines[:-1] else ''

        block = re.search(r'\bfor\s+\d+\s+participants\s+from\s+(.+?)(?=and recommended for|Accessibility info|Working language|Organiser:|$)', text, re.I | re.S)
        eligibility = proof = None
        if block:
            groups = ' '.join(block.group(1).split())
            status, _ = azerbaijan_eligibility('for 1 participants from ' + groups)
            # The block is SALTO's complete list, so a missing Azerbaijan means ‘not open’.
            eligibility = 'eligible' if status == 'eligible' else 'excluded'
            named = re.search(AZ, groups, re.I)
            proof = ('SALTO iştirakçı siyahısında Azərbaycan var' if named else 'SALTO iştirakçı qrupuna Azərbaycan daxildir') if status == 'eligible' else None
        organiser = re.search(r'Organiser:\s*\n(.+)', text)
        fee = re.search(r'Participation fee\n(.+?)\nAccommodation and food\n(.+?)\nTravel reimbursement', text, re.S)
        free = bool(fee and re.search(r'no (?:participation )?fee|free of charge|\bfree\b|no participation', fee.group(1), re.I))
        hosted = bool(fee and re.search(r'\b(?:covered|provided)\b', fee.group(2), re.I) and not re.search(r'\bnot (?:covered|provided)', fee.group(2), re.I))
        costs = 'full' if free and (hosted or online) else 'partial' if hosted else 'unknown'
        facts = {
            'deadline': stated_deadline(text), 'kind': kind, 'is_online': online,
            'country': '' if online else country_name(country), 'city': '' if online or city.strip().upper() == 'TBC' else city.strip(),
            'start_date': start, 'end_date': end, 'organizer': organiser.group(1) if organiser else '',
            'costs': costs, 'eligibility': eligibility, 'eligibility_proof': proof, 'excerpt': clean_text(summary, 400),
        }
        return ScrapedRawItem(source_name=self.name, source_url=url, raw_title=title, raw_html='', raw_text=text,
                              source_scope='global', source_program='Erasmus+' if 'Erasmus+' in text else 'SALTO-Youth', facts=facts)
