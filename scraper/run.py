#!/usr/bin/env python3
"""Public volunteering sources → Azerbaijan eligibility → dated drafts, or published rows
when AUTO_PUBLISH is on and every rule in publish.py holds. AI is opt-in."""
import argparse
from datetime import datetime, timezone
from functools import partial
import json
import os
from pathlib import Path
import sys

current_dir = os.path.dirname(os.path.abspath(__file__))
parent_dir = os.path.dirname(current_dir)
if parent_dir not in sys.path:
    sys.path.insert(0, parent_dir)
try:
    from dotenv import load_dotenv
    load_dotenv()
    load_dotenv(os.path.join(current_dir, '.env'))
    load_dotenv(os.path.join(parent_dir, '.env'))
except ImportError:
    pass

from scraper.db import DatabaseClient
from scraper.dates import stated_deadline
from scraper.eligibility import azerbaijan_eligibility
from scraper.normalizer import OpportunityNormalizer
from scraper.publish import draft_reason, safe_url, title_key, url_key
from scraper.report import write_summary
from scraper.sources.catalog import CATALOG, BY_ID, source_catalog
from scraper.sources.edumap import EdumapSource
from scraper.sources.esc import EscSource
from scraper.sources.euneighbours import EuNeighboursSource
from scraper.sources.html import HtmlSource
from scraper.sources.salto import SaltoYouthSource

ADAPTERS = {'edumap': EdumapSource, 'esc': EscSource, 'euneighbours': EuNeighboursSource, 'salto': SaltoYouthSource}
SOURCES = {entry['id']: partial(ADAPTERS.get(entry.get('adapter'), HtmlSource), entry) for entry in CATALOG}
DEFAULT_LIMIT = 5
DEFAULT_MAX_PUBLISH = 10


def env_flag(name):
    return os.getenv(name, '').strip().lower() in ('1', 'true', 'yes', 'on')


def eligibility_of(raw):
    """(status, reason): an adapter's structured answer first, then the wording rules."""
    if raw.facts.get('eligibility'):
        status = raw.facts['eligibility']
        return status, raw.facts.get('eligibility_proof') or {'excluded': 'Azerbaijan is not among the participant countries'}.get(status, 'Azerbaijan is not confirmed in the text')
    status, reason = azerbaijan_eligibility(raw.raw_text)
    # Verified local providers serve local applicants; still respect explicit exclusions.
    if (raw.source_scope == 'local' and status == 'review'
            and reason == 'No explicit participant-country requirements found'
            and BY_ID.get(raw.source_name, {}).get('scope') == 'local'):
        return 'eligible', 'Local Azerbaijani provider; individual eligibility still needs review'
    return status, reason


def save_report(name, value):
    output = Path(current_dir) / 'output'
    output.mkdir(parents=True, exist_ok=True)
    (output / name).write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog='For hackathons: python3 scrape.py --category hackathons --help')
    parser.add_argument('--source', choices=list(SOURCES) + ['all'], default='all', help='Provider id; see --list-sources')
    parser.add_argument('--scope', choices=['all', 'local', 'global'], default='all', help='Only Azerbaijani providers or international providers')
    parser.add_argument('--list-sources', action='store_true', help='Show providers and collection modes without crawling')
    parser.add_argument('--limit', type=int, help=f'Maximum calls per listing provider (1–50); default is the catalog value or {DEFAULT_LIMIT}')
    parser.add_argument('--pages', type=int, default=1, help='Maximum listing pages per source, following next-page links (1–5)')
    parser.add_argument('--dry-run', action='store_true', help='Do not write to Supabase')
    parser.add_argument('--publish', action=argparse.BooleanOptionalAction, default=env_flag('AUTO_PUBLISH'), help='Publish items that pass every rule; default follows AUTO_PUBLISH, which is off')
    parser.add_argument('--max-publish', type=int, default=int(os.getenv('AUTO_PUBLISH_MAX') or DEFAULT_MAX_PUBLISH), help=f'Most items published in one run (default {DEFAULT_MAX_PUBLISH})')
    parser.add_argument('--save-json', action='store_true', help='Also export parsed drafts to JSON')
    parser.add_argument('--use-ai', action='store_true', help='Explicitly enable Gemini normalization (uses tokens)')
    args = parser.parse_args()
    if args.limit is not None and not 1 <= args.limit <= 50:
        parser.error('--limit must be between 1 and 50')
    if not 1 <= args.pages <= 5:
        parser.error('--pages must be between 1 and 5')
    if not 0 <= args.max_publish <= 50:
        parser.error('--max-publish must be between 0 and 50')
    entries = source_catalog(args.scope)
    if args.source != 'all':
        entries = [entry for entry in entries if entry['id'] == args.source]
        if not entries:
            parser.error('--source is outside the selected --scope')
    if args.list_sources:
        for entry in entries:
            print(f"{entry['id']:20} {entry['scope']:6} {entry['mode']:8} {entry['name']} — {entry['url']}")
        print(f'{len(entries)} source(s). listing = dated calls; program = programme information; manual = browser/API integration needed.')
        return
    normalizer = OpportunityNormalizer(use_ai=args.use_ai)
    print(f"[pipeline] {'Gemini enabled' if normalizer.api_key else 'Local rules only — no AI tokens'}")
    db = DatabaseClient()
    if not args.dry_run and db.client is None:
        parser.error('No database connection. Configure Supabase or run with --dry-run; no drafts were inserted.')
    print(f"[pipeline] Auto-publish {f'on, at most {args.max_publish} item(s)' if args.publish else 'off — everything stays a draft'}")
    save_report('source-catalog.json', entries)
    # Existing rows, drafts included. If this read fails the run stops: duplicates could not be ruled out.
    existing = list(db.open_rows())
    known_urls = {url_key(row['url']) for row in existing}
    known_titles = {title_key(row['title'], row['deadline']) for row in existing}
    raw_items, source_results = [], []
    for entry in entries:
        if entry['mode'] == 'manual':
            source_results.append({'id': entry['id'], 'status': 'manual', 'reason': entry['note'], 'items': 0})
            continue
        result = {'id': entry['id'], 'mode': entry['mode'], 'items': 0, 'already_known': 0}
        source_results.append(result)
        try:
            collector = SOURCES[entry['id']]()
            collector.pages = args.pages
            collector.known = known_urls
            collector.skipped_known = 0
            items = collector.fetch_opportunities(limit=args.limit or entry.get('limit', DEFAULT_LIMIT))
            raw_items.extend(items)
            result.update(status='collected' if items or collector.skipped_known else 'no_calls', items=len(items), already_known=collector.skipped_known)
            print(f"[{entry['id']}] {len(items)} new page(s) collected, {collector.skipped_known} already on the platform")
        except Exception as error:
            # One unavailable provider must not abort every other source.
            result.update(status='unavailable', reason=str(error))
            print(f"[{entry['id']}] unavailable: {error}")
    save_report('source-status.json', source_results)

    review_items, program_items, parsed_items, decisions = [], [], [], []
    seen = set()
    counts = dict(excluded=0, duplicate=0, expired=0, eligible=0, inserted=0, published=0, drafts=0, deferred=0, failed=0)
    today = datetime.now(timezone.utc).date()

    def decide(raw, outcome, reason=''):
        decisions.append({'source': raw.source_name, 'title': raw.raw_title, 'url': raw.source_url, 'outcome': outcome, 'reason': reason})

    def review(raw, reason):
        review_items.append({**raw.model_dump(), 'review_reason': reason})
        decide(raw, 'review', reason)

    for raw in raw_items:
        if not safe_url(raw.source_url):
            review(raw, 'Not a plain https link')
            continue
        key = url_key(raw.source_url)
        if key in seen or key in known_urls:
            counts['duplicate'] += 1
            decide(raw, 'duplicate')
            continue
        seen.add(key)
        if raw.source_mode == 'program':
            program_items.append({**raw.model_dump(), 'review_reason': 'Programme information; current recruitment and deadline must be checked'})
            decide(raw, 'program')
            continue
        status, reason = eligibility_of(raw)
        if status == 'excluded':
            counts['excluded'] += 1
            decide(raw, 'excluded', reason)
            continue
        deadline = raw.facts.get('deadline') or stated_deadline(raw.raw_text)
        if status != 'eligible' or not deadline:
            review(raw, reason if status != 'eligible' else 'No stated application deadline')
            continue
        if deadline < today.isoformat():
            counts['expired'] += 1
            decide(raw, 'expired', f'Deadline {deadline}')
            continue
        # Avoid spending tokens on already imported opportunities.
        if db.exists_by_url(raw.source_url):
            counts['duplicate'] += 1
            decide(raw, 'duplicate')
            continue
        counts['eligible'] += 1
        try:
            opportunity = normalizer.normalize(raw)
            opportunity.deadline = deadline  # Preserve the source's stated deadline, including with AI enabled.
            opportunity.published = False
            parsed_items.append((raw, opportunity))
        except Exception as error:
            review(raw, f'Normalization failed: {error}')

    ready = []
    # Nearest deadlines first, so the publishing cap never leaves the most urgent calls behind.
    for raw, opportunity in sorted(parsed_items, key=lambda pair: str(pair[1].deadline)):
        key = title_key(opportunity.title, opportunity.deadline)
        if key in known_titles:
            counts['duplicate'] += 1
            decide(raw, 'duplicate', 'Same title and deadline')
            continue
        known_titles.add(key)
        reason = draft_reason(opportunity, raw, BY_ID.get(raw.source_name, {}), eligibility_of(raw)[0], today)
        if reason is None and not args.publish:
            reason = 'Avtomatik dərc söndürülüb (AUTO_PUBLISH)'
        if reason is None and sum(item.published for _, item, _ in ready) >= args.max_publish:
            # Not stored as a draft: a stored row counts as a duplicate and would never be published.
            counts['deferred'] += 1
            decide(raw, 'deferred', f'Günlük limit ({args.max_publish}); növbəti icrada dərc olunacaq')
            continue
        opportunity.published = reason is None
        ready.append((raw, opportunity, reason))

    # Always overwrite reports so old unclear calls cannot look like today's results.
    save_report('eligibility-review.json', review_items)
    save_report('programs-review.json', program_items)
    if args.save_json or args.dry_run:
        db.save_to_json_file([opportunity for _, opportunity, _ in ready], output_dir=os.path.join(current_dir, 'output'))
    for raw, opportunity, reason in ready:
        if not args.dry_run:
            if not db.insert_opportunity(opportunity):
                counts['failed'] += 1
                decide(raw, 'failed', 'Not written to the database')
                continue
            counts['inserted'] += 1
        counts['published' if opportunity.published else 'drafts'] += 1
        decide(raw, 'published' if opportunity.published else 'draft', reason or '')
    summary = {'crawled': len(raw_items), 'parsed': len(parsed_items), 'needs_review': len(review_items), 'program_pages': len(program_items), 'dry_run': args.dry_run, 'auto_publish': args.publish, **counts}
    warning = None
    if raw_items and not ready:
        days = db.days_since_new_row()
        warning = f'{len(raw_items)} səhifə oxundu, amma platformaya yeni elan əlavə olunmadı' + (f'; son yeni elan {days} gün əvvəl əlavə olunub.' if isinstance(days, int) else '.')
        print(f'::warning title=Yeni elan yoxdur::{warning}')
    save_report('summary.json', summary)
    save_report('decisions.json', decisions)
    write_summary(Path(current_dir) / 'output' / 'summary.md', summary, source_results, decisions, warning)
    print('[summary] ' + json.dumps(summary))
    print('[reports] scraper/output/: summary.md, decisions.json, source-status.json, programs-review.json, eligibility-review.json, summary.json')
    attempted = [result for result in source_results if result['status'] != 'manual']
    if attempted and all(result['status'] == 'unavailable' for result in attempted):
        sys.exit('[error] Every source failed; nothing was collected.')
    if counts['failed']:
        sys.exit(f"[error] {counts['failed']} item(s) could not be written to the database.")


if __name__ == '__main__':
    main()
