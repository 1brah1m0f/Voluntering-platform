"""Edumap.az volunteering category: local calls with a structured ‘Son müraciət’ date.

Edumap republishes other organisations' calls, so its items always stay drafts.
"""
import re
from urllib.parse import urljoin, urlsplit

from bs4 import BeautifulSoup

from .html import HtmlSource, SourceUnavailable
from ..dates import stated_deadline
from ..eligibility import azerbaijan_eligibility
from ..models import ScrapedRawItem
from ..publish import clean_text, safe_url


class EdumapSource(HtmlSource):
    def detail_links(self, html):
        links = []
        for card in BeautifulSoup(html, 'html.parser').select('main article'):
            anchor = card.select_one('h2 a[href]')
            if not anchor or 'Bitib' in card.stripped_strings:  # ‘Bitib’ marks a closed call
                continue
            url = urljoin(self.spec['url'], anchor['href'])
            if self._same_site(url) and url not in links:
                links.append(url)
        return links

    def parse_detail(self, html, url):
        article = BeautifulSoup(html, 'html.parser').select_one('main article')
        heading = article.select_one('h1') if article else None
        if heading is None:
            raise SourceUnavailable('No announcement text')
        info = {}
        for item in article.select('li'):
            label, separator, value = ' '.join(item.get_text(' ', strip=True).split()).partition(':')
            if separator and label in ('Növ', 'Təşkilat', 'Yer', 'Son müraciət'):
                info[label] = value.strip()
        apply = next((a['href'] for a in article.select('a[href]') if a.get_text(' ', strip=True).startswith('Müraciət et')
                      or (a.get('aria-label') or '').startswith('Müraciət et')), '')
        # Skip the site's own notices and advertising around the announcement.
        for element in article.select('aside, [role=note], [role=complementary], nav, ul, ol, script, style, button'):
            element.decompose()
        body = [' '.join(p.get_text(' ', strip=True).split()) for p in article.select('p')]
        body = [line for line in body if line and not re.search(r'edumap|^Müraciət bu saytda|dostlarınızla paylaşın', line, re.I)]
        text = '\n'.join(body)
        status, _ = azerbaijan_eligibility(text)
        excerpt = clean_text(' '.join(body), 300)
        host = urlsplit(apply).hostname if safe_url(apply) else None
        facts = {
            'deadline': stated_deadline(f"Son müraciət: {info.get('Son müraciət', '')}"), 'kind': 'volunteering', 'is_online': info.get('Yer') == 'Onlayn',
            'country': '' if info.get('Yer') == 'Onlayn' else 'Azərbaycan', 'city': '' if info.get('Yer') in (None, 'Onlayn', 'Regionlar') else clean_text(info['Yer'], 60),
            'start_date': None, 'end_date': None, 'organizer': clean_text(info.get('Təşkilat'), 120), 'costs': 'unknown',
            'eligibility': 'excluded' if status == 'excluded' else 'eligible',
            'eligibility_proof': None if status == 'excluded' else 'Azərbaycandaxili könüllülük elanı',
            'excerpt': excerpt + (f' Müraciət: {host}.' if host else ''),
        }
        return ScrapedRawItem(source_name=self.name, source_url=url, raw_title=heading.get_text(' ', strip=True), raw_html='', raw_text=text,
                              source_scope='local', source_program=info.get('Təşkilat') or self.spec['program'], facts=facts)
