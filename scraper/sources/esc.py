"""European Solidarity Corps volunteering from the European Youth Portal's public JSON search."""
from datetime import date
from urllib.parse import urlencode, urljoin

from .html import HtmlSource, SourceUnavailable
from ..countries import country_name
from ..models import ScrapedRawItem
from ..publish import clean_text, url_key

API = 'https://youth.europa.eu/api/rest/eyp/v1/search_en'
PAGE_SIZE = 200
MAX_PAGES = 10


class EscSource(HtmlSource):
    def fetch_page(self, offset):
        today = date.today().isoformat() + 'T00:00:00'
        query = {'type': 'Opportunity', 'size': PAGE_SIZE, 'from': offset, 'filters[status]': 'open'}
        for field in ('date_end', 'date_application_end'):
            query |= {f'filters[{field}][operator]': '>=', f'filters[{field}][value]': today, f'filters[{field}][type]': 'must'}
        data = self._get(f'{API}?{urlencode(query)}', content_type='json').json()
        hits = data.get('hits', {}).get('hits')
        if hits is None:
            raise SourceUnavailable('Unexpected API answer')
        # During portal maintenance the same address returns articles from another index.
        if any(hit.get('_index') != 'esc_opportunity' for hit in hits):
            raise SourceUnavailable('Portal returned other content instead of opportunities (maintenance?)')
        return [hit.get('_source') or {} for hit in hits]

    def fetch_opportunities(self, limit=10):
        records, today = {}, date.today().isoformat()
        for page in range(MAX_PAGES):
            batch = self.fetch_page(page * PAGE_SIZE)
            records.update({record.get('opid'): record for record in batch if record.get('opid')})
            if len(batch) < PAGE_SIZE:
                break
        # The server filter is only a shortcut; every condition is checked again here.
        items = []
        for record in records.values():
            try:
                if (record.get('status') == 'open' and 'AZ' in (record.get('volunteer_countries') or [])
                        and not record.get('has_no_deadline') and (record.get('date_application_end') or '')[:10] >= today):
                    items.append(self.parse_record(record))
            except (TypeError, ValueError, AttributeError) as error:
                print(f"[esc] Skipped malformed record: {type(error).__name__}")
        new = [item for item in items if url_key(item.source_url) not in self.known]
        self.skipped_known = len(items) - len(new)
        return sorted(new, key=lambda item: item.facts['deadline'])[:limit]

    def parse_record(self, record):
        funding = record.get('funding_programme') or {}
        text = clean_text(record.get('description'), 4000)
        facts = {
            'deadline': record['date_application_end'][:10], 'kind': 'volunteering', 'is_online': False,
            'country': country_name(record.get('country')), 'city': clean_text(record.get('town'), 60),
            'start_date': (record.get('date_start') or '')[:10] or None, 'end_date': (record.get('date_end') or '')[:10] or None,
            'organizer': clean_text(record.get('organisation_name'), 120),
            # ESC covers travel, accommodation, food, insurance and pocket money for volunteers:
            # https://youth.europa.eu/solidarity/young-people/volunteering_en
            'costs': 'full' if record.get('is_esc_related') and funding.get('is_volunteering') else 'unknown',
            'eligibility': 'eligible', 'eligibility_proof': 'Elanın “volunteer_countries” siyahısında AZ var',
            'excerpt': clean_text(text, 400),
        }
        return ScrapedRawItem(source_name=self.name, source_url=urljoin(API, f"/solidarity/opportunity/{int(record['opid'])}_en"),
                              raw_title=str(record.get('title') or ''), raw_html='', raw_text=text,
                              source_scope='global', source_program='European Solidarity Corps', facts=facts)
