"""Watches the volunteering programmes of Azerbaijan: what opened, what ended, what no longer answers.

src/content/local-programs.json is written by hand, because the minimum requirements have to be read
by a person. This looks every day for the reasons to open that file:

- new: a call on a portal or on an organiser's news page that the file doesn't know;
- again: a page of a programme that is closed in the file names a last day that is still ahead;
- date: the page of a programme with an open round names another last day than the file;
- ended: the last day of a round has passed, or its form or page is gone.

It changes neither the file nor the database. With --issue it keeps one GitHub issue up to date and
adds a comment only when something is there for the first time. Calls that were looked at and left out
are in local_reviewed.json, so that they don't come back. Pages are read as in the daily collection:
robots.txt is respected, and a site that refuses is reported, not worked around.

    python -m scraper.local_watch
"""
import argparse
import json
import os
import re
import sys
from dataclasses import dataclass
from datetime import date, timedelta
from pathlib import Path
from urllib.parse import urlsplit

import requests
from bs4 import BeautifulSoup

from .dates import MONTHS, stated_deadline
from .local_programs import FILE, baku_today, problems
from .publish import clean_text, safe_url, url_key
from .report import plain
from .sources.catalog import CATALOG
from .sources.edumap import EdumapSource
from .sources.html import RECRUITMENT, VOLUNTEER, HtmlSource, SourceUnavailable

REVIEWED = Path(__file__).with_name('local_reviewed.json')
# Portals that repeat the calls of others. They are read here only, not saved as drafts: most of what
# they have is in the file already, under the organiser's own link.
PORTALS = [
    {'id': 'inkishaf', 'name': 'İnkişaf.az', 'url': 'https://inkishaf.az/az/volunteering', 'link_pattern': r'^/az/volunteering/[^/]+/?$'},
    {'id': 'careerbridge', 'name': 'CareerBridge', 'url': 'https://careerbridge.az/', 'link_pattern': r'^/[^/]+/?$'},
    {'id': 'uniaz', 'name': 'UniAz', 'url': 'https://uniaz.info/announcements', 'link_pattern': r'^/announcements/[^/]+/?$'},
]
# A page whose newest date is older than this is an old announcement.
FRESH_DAYS = 45
MOST_PAGES = 12
TITLE = 'Yerli proqramlar: baxılmalı olanlar'
KINDS = {'new': 'Yeni elan', 'again': 'Yenidən qəbul edir', 'date': 'Son tarix fərqlidir', 'ended': 'Bitib və ya açılmır'}
MARK = re.compile(r'<!-- seen: (\[.*?\]) -->', re.S)
FORM_CLOSED = re.compile(r'no longer accepting responses|artıq cavab qəbul etmir|cavablar(?:ın)? qəbulu? dayandırılıb|больше не принимает ответы', re.I)
# Words that many programmes have in their names, so they don't tell which one it is.
COMMON = {'konullu', 'konulluler', 'konulluleri', 'konulluluk', 'proqram', 'proqrami', 'proqramina', 've', 'baki', 'azerbaycan', 'gencler', 'agentliyi', 'nazirliyi'}
LETTERS = str.maketrans('əıöüğşçâ', 'eiougsca')


@dataclass(frozen=True)
class Finding:
    kind: str
    title: str
    url: str
    detail: str

    @property
    def key(self):
        """The same thing keeps its key from day to day; another last day is news."""
        return f'{self.kind}|{url_key(self.url)}|{self.title if self.kind != "new" else ""}|{self.detail if self.kind in ("again", "date") else ""}'


def words(text):
    # 'İ'.lower() is two characters; the dot is dropped here.
    return re.findall(r'[a-z0-9]+', (text or '').replace('İ', 'i').replace('I', 'ı').lower().translate(LETTERS))


def program_of(title, programs):
    """The programme a headline is about, or None. The one with most of its own words there wins."""
    there = words(title)
    best, score = None, 0
    for program in programs:
        for name in [program['name'], *program['aka']]:
            own = [w for w in words(name) if w not in COMMON]
            # Endings change ("Kəlbəcər", "Kəlbəcərin"), so a longer word may only begin the same.
            found = bool(own) and all(any(t == w or (len(w) > 4 and t.startswith(w)) for t in there) for w in own)
            if found and len(own) > score:
                best, score = program, len(own)
    return best


def dates_in(text):
    """Every full date of a page: 25.12.2026, 2026-12-25, 25 dekabr 2026."""
    found = []
    for y, m, d in re.findall(r'\b(20\d\d)-(\d\d)-(\d\d)\b', text):
        found.append((y, m, d))
    for d, m, y in re.findall(r'\b(\d{1,2})[./](\d{1,2})[./](20\d\d)\b', text):
        found.append((y, m, d))
    names = list(MONTHS)
    for d, name, y in re.findall(r'\b(\d{1,2})\s+(' + '|'.join(names) + r')\s+(20\d\d)', text, re.I):
        found.append((y, names.index(name.lower()) + 1, d))
    days = []
    for y, m, d in found:
        try:
            days.append(date(int(y), int(m), int(d)))
        except ValueError:
            pass
    return days


def last_day(text, today):
    """The stated last day when it is still ahead."""
    stated = stated_deadline(text)
    return stated if stated and stated >= today.isoformat() else None


def too_old(text, today):
    days = dates_in(text)
    return bool(days) and max(days) < today - timedelta(days=FRESH_DAYS)


def posted(html, title):
    """The date by the headline. Pages often have it outside the text, and other news with newer dates below."""
    text, days = ' '.join(readable(html).split()), []
    for match in re.finditer(re.escape(' '.join(title.split())), text):
        days += dates_in(text[max(0, match.start() - 60):match.start()] + ' | ' + text[match.end():match.end() + 60])
    return max(days, default=None)


def judge_call(title, url, text, programs, today):
    """A call that the file doesn't know by its link."""
    ahead = last_day(text, today)
    if not ahead and (stated_deadline(text) or too_old(text, today)):
        return None
    program = program_of(title, programs)
    when = f'son tarix {ahead}' if ahead else 'son tarix yazılmayıb'
    if program is None:
        return Finding('new', title, url, when)
    if program['status'] == 'rolling' or (program['status'] == 'open' and ahead in (None, program['deadline'])):
        return None
    if program['status'] == 'open':
        return Finding('date', program['name'], url, f"səhifədə {ahead}, bizdə {program['deadline']}") if program['deadline'] >= today.isoformat() else Finding('again', program['name'], url, when)
    # Announced without a last day: "check" says just that already.
    if program['status'] == 'check' and not ahead:
        return None
    return Finding('again', program['name'], url, when)


def judge_page(program, url, text, today):
    """A page that the file links to."""
    ahead = last_day(text, today)
    if program['status'] in ('closed', 'check'):
        return Finding('again', program['name'], url, f'son tarix {ahead}') if ahead else None
    if program['status'] == 'open' and ahead and ahead != program['deadline'] and program['deadline'] >= today.isoformat():
        return Finding('date', program['name'], url, f"səhifədə {ahead}, bizdə {program['deadline']}")
    return None


def form_closed(url, text):
    return '/closedform' in urlsplit(url).path or bool(FORM_CLOSED.search(text))


def readable(html):
    soup = BeautifulSoup(html, 'html.parser')
    for element in soup.select('script, style, nav, footer'):
        element.decompose()
    return soup.get_text('\n', strip=True)


def page_source(url):
    # Two seconds between the pages of one site.
    return HtmlSource({'id': 'page', 'name': 'page', 'url': url, 'mode': 'program', 'scope': 'local'}, request_delay=2.0)


def watch_programs(programs, reviewed, today, notes, source_for=page_source):
    findings, sources = [], {}
    settled = {url_key(u) for u in reviewed}
    for program in programs:
        if program['status'] == 'open' and program['deadline'] < today.isoformat():
            findings.append(Finding('ended', program['name'], program['url'], f"son tarix {program['deadline']} keçib"))
            continue
        for url in dict.fromkeys(u for u in (program['url'], program['info_url']) if u):
            source = sources.setdefault(urlsplit(url).netloc, None) or source_for(url)
            sources[urlsplit(url).netloc] = source
            try:
                response = source._get(url)
            except requests.HTTPError as error:
                code = error.response.status_code
                if code in (404, 410) and program['status'] in ('open', 'rolling', 'check'):
                    findings.append(Finding('ended', program['name'], url, f'səhifə yoxdur ({code})'))
                else:
                    notes.append((program['name'], url, f'HTTP {code}'))
                continue
            except (requests.RequestException, SourceUnavailable) as error:
                notes.append((program['name'], url, type(error).__name__ if isinstance(error, requests.RequestException) else str(error)))
                continue
            text = readable(response.text)
            if url == program['url'] and program['status'] in ('open', 'rolling') and form_closed(response.url, text):
                findings.append(Finding('ended', program['name'], url, 'forma bağlıdır'))
                break
            found = judge_page(program, url, text, today)
            # Another last day there was looked at, and the file says why it has its own.
            if found and not (found.kind == 'date' and url_key(url) in settled):
                findings.append(found)
    return findings


def call_sources():
    """Portals, and the news pages of organisers that the daily collection reads too."""
    listings = [e for e in CATALOG if e['scope'] == 'local' and e['mode'] == 'listing']
    portals = [{**p, 'mode': 'listing', 'scope': 'local', 'volunteer_only': True, 'portal': True} for p in PORTALS]
    return [EdumapSource(e) if e.get('adapter') == 'edumap' else HtmlSource(e) for e in listings + portals]


def watch_calls(programs, reviewed, today, notes, sources=None):
    known = {url_key(u) for p in programs for u in (p['url'], p['info_url']) if u} | {url_key(u) for u in reviewed}
    findings = []
    for source in call_sources() if sources is None else sources:
        try:
            links = [u for u in source.listing_links() if url_key(u) not in known]
        except (requests.RequestException, SourceUnavailable) as error:
            notes.append((source.spec['name'], source.spec['url'], str(error)))
            continue
        for url in links[:MOST_PAGES]:
            known.add(url_key(url))
            try:
                html = source._get(url).text
                item = source.parse_detail(html, url)
            except (requests.RequestException, SourceUnavailable) as error:
                notes.append((source.spec['name'], url, str(error)))
                continue
            if item is None or not safe_url(url) or not VOLUNTEER.search(item.raw_title + ' ' + item.raw_text[:1500]):
                continue
            # Portals also list internships; an organiser's news also reports on its volunteers.
            if not (VOLUNTEER if source.spec.get('portal') else RECRUITMENT).search(item.raw_title):
                continue
            text = item.raw_text + (f"\nSon tarix: {item.facts['deadline']}" if item.facts.get('deadline') else '')
            day = posted(html, item.raw_title)
            if day and day < today - timedelta(days=FRESH_DAYS) and not last_day(text, today):
                continue
            found = judge_call(clean_text(item.raw_title, 120), url, text, programs, today)
            if found:
                findings.append(found)
    return findings


def unique(findings):
    return list({f.key: f for f in findings}.values())


def as_markdown(findings, notes, today):
    lines = [f'Son yoxlama: {today.isoformat()} · `scraper/local_watch.py`', '']
    for kind, label in KINDS.items():
        of_kind = [f for f in findings if f.kind == kind]
        if of_kind:
            lines += [f'### {label}', *(f'- [{plain(f.title)}](<{f.url}>) — {plain(f.detail)}' for f in of_kind), '']
    if not findings:
        lines += ['Baxılmalı heç nə yoxdur.', '']
    if notes:
        lines += ['<details><summary>Oxunmayan səhifələr: ' + str(len(notes)) + '</summary>', '',
                  *(f'- {plain(name)}: {plain(urlsplit(url).netloc)} — {plain(why)}' for name, url, why in notes), '', '</details>', '']
    if findings:
        lines += ['Dəyişiklik `src/content/local-programs.json` faylında edilir. Lazım olmayan elanın linki `scraper/local_reviewed.json` faylına yazılır.', '']
    return '\n'.join(lines)


def seen_before(body):
    match = MARK.search(body or '')
    try:
        return set(json.loads(match.group(1))) if match else set()
    except ValueError:
        return set()


def with_mark(text, findings):
    # "-->" can't be part of it: < and > are written as escapes.
    keys = json.dumps(sorted(f.key for f in findings), ensure_ascii=False).replace('<', '\\u003c').replace('>', '\\u003e')
    return f'{text}\n<!-- seen: {keys} -->\n'


def update_issue(findings, text, api=None, call=requests.request):
    """One issue for all; a comment names only what was not in it before."""
    api = api or f"https://api.github.com/repos/{os.environ['GITHUB_REPOSITORY']}"
    headers = {'Authorization': f"Bearer {os.environ['GITHUB_TOKEN']}", 'Accept': 'application/vnd.github+json'}

    def ask(method, path, **json_body):
        response = call(method, api + path, headers=headers, timeout=30, **({'json': json_body} if json_body else {}))
        response.raise_for_status()
        return response.json()

    # Only an issue of the workflow itself: anyone can open one with the same title in a public repository.
    issue = next((i for i in ask('GET', '/issues?state=open&creator=github-actions%5Bbot%5D&per_page=100')
                  if i['title'] == TITLE and 'pull_request' not in i), None)
    body = with_mark(text, findings)
    if issue is None:
        if not findings:
            return 'heç nə yoxdur, issue açılmadı'
        return f"issue açıldı: {ask('POST', '/issues', title=TITLE, body=body)['html_url']}"
    before = seen_before(issue['body'])
    fresh = [f for f in findings if f.key not in before]
    ask('PATCH', f"/issues/{issue['number']}", body=body)
    if fresh:
        ask('POST', f"/issues/{issue['number']}/comments", body='\n'.join(f'- {KINDS[f.kind]}: [{plain(f.title)}](<{f.url}>) — {plain(f.detail)}' for f in fresh))
    return f"issue yeniləndi ({len(fresh)} yeni): {issue['html_url']}"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--issue', action='store_true', help='keep the GitHub issue up to date (GITHUB_TOKEN, GITHUB_REPOSITORY)')
    args = parser.parse_args(argv)
    data = json.loads(FILE.read_text(encoding='utf-8'))
    wrong = problems(data)
    if wrong:
        print('\n'.join(f'::error::{w}' for w in wrong))
        return 1
    today, notes = baku_today(), []
    reviewed = json.loads(REVIEWED.read_text(encoding='utf-8'))
    findings = unique(watch_calls(data['programs'], reviewed, today, notes) + watch_programs(data['programs'], reviewed, today, notes))
    text = as_markdown(findings, notes, today)
    print(text)
    if os.getenv('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as handle:
            handle.write(f'## {TITLE}\n\n{text}')
    if args.issue:
        print(update_issue(findings, text))
    return 0


if __name__ == '__main__':
    sys.exit(main())
