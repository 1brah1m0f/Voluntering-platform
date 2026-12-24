"""Local programmes: src/content/local-programs.json -> rows of public.opportunities.

The file is the one place where the volunteering programmes of Azerbaijan are kept. The site and
the app show it as it is, and a programme that takes applications also gets one published opening,
so that people can save it, share it and find it in the list. The table needs a deadline: a
programme that takes applications all the time gets OPEN_ENDED, which the site and the app show as
"Daimi qəbul". When a programme stops, its opening gets yesterday's date: those who saved it see
that it is closed. status "check" is for programmes with a page to apply on, but no sign that anyone
is taken now: they are listed with the others, but get no opening.

Runs when the file changes (.github/workflows/local-programs.yml), not daily, so what an admin
changes in the panel stays until then.

    python -m scraper.local_programs --dry-run
"""
import argparse
import json
import re
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

from .models import VALID_INTERESTS, OpportunityModel
from .publish import safe_url, url_key

FILE = Path(__file__).resolve().parent.parent / 'src' / 'content' / 'local-programs.json'
# The same date as OPEN_ENDED in src/app/util.ts and openEnded in mobile/lib/data/model.dart.
OPEN_ENDED = '2099-12-31'
MONTHS = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avqust', 'sentyabr', 'oktyabr', 'noyabr', 'dekabr']
LISTS = [('Minimum şərtlər', 'requirements', False), ('Sənədlər', 'documents', False),
         ('Seçim mərhələləri', 'steps', True), ('Könüllü nə qazanır', 'benefits', False)]
COLUMNS = ['title', 'program', 'organizer', 'kind', 'country', 'city', 'is_online', 'interests',
           'deadline', 'start_date', 'end_date', 'costs', 'url', 'description']


def baku_today():
    return datetime.now(timezone(timedelta(hours=4))).date()


def describe(program, checked):
    """Plain text with lists. src/app/details.ts and mobile/lib/data/details.dart read it back."""
    blocks = [program['about']]
    for title, key, numbered in LISTS:
        if program[key]:
            blocks.append('\n'.join([f'{title}:'] + [f'{i}. {x}' if numbered else f'• {x}' for i, x in enumerate(program[key], 1)]))
    if program['note']:
        blocks.append(program['note'])
    day = date.fromisoformat(checked)
    blocks.append(f'Məlumat {day.day} {MONTHS[day.month - 1]} {day.year} tarixində yoxlanılıb.')
    return '\n\n'.join(blocks)


def problems(data):
    """What is wrong with the file, in words; empty when it can be used."""
    found, seen = [], {}
    try:
        date.fromisoformat(data['checked'])
    except (KeyError, ValueError):
        found.append('checked: YYYY-MM-DD lazımdır')
    for p in data.get('programs', []):
        def bad(what):
            found.append(f"{p.get('id', '?')}: {what}")
        if not re.fullmatch(r'[a-z0-9]+(-[a-z0-9]+)*', p.get('id', '')):
            bad('id kiçik latın hərfləri və tire ilə yazılmalıdır')
        for key in ('id', 'name', 'url'):
            value = url_key(p.get(key, '')) if key == 'url' else p.get(key)
            if value in seen.setdefault(key, set()):
                bad(f'{key} təkrarlanır')
            seen[key].add(value)
        for key, longest in (('name', 60), ('title', 160), ('organizer', 120), ('tagline', 90), ('about', 600)):
            if not 3 <= len(p.get(key) or '') <= longest:
                bad(f'{key}: 3–{longest} simvol')
        if p.get('status') not in ('open', 'rolling', 'check', 'closed'):
            bad('status: open, rolling, check və ya closed')
        if (p.get('status') == 'closed') != bool(p.get('season')):
            bad('season yalnız status closed olanda yazılır')
        if (p.get('status') == 'open') != bool(p.get('deadline')):
            bad('son tarix yalnız status open olanda yazılır')
        for key in ('deadline', 'start_date', 'end_date'):
            if p.get(key) and not re.fullmatch(r'20\d\d-\d\d-\d\d', p[key]):
                bad(f'{key}: YYYY-MM-DD')
        if p.get('note') and not (len(p['note']) <= 400 and p['note'].endswith('.')):
            bad('note: bir-iki cümlə, 400 simvola qədər')
        if not p.get('requirements'):
            bad('minimum şərtlər yazılmayıb')
        for _, key, _ in LISTS:
            if any(not str(x).strip() or '\n' in str(x) for x in p.get(key) or []):
                bad(f'{key}: hər şərt bir sətirdir')
        if set(p.get('interests') or []) - set(VALID_INTERESTS):
            bad('naməlum mövzu')
        if not safe_url(p.get('url')) or (p.get('info_url') and not safe_url(p['info_url'])):
            bad('link https olmalıdır')
    return found


def to_row(program, checked):
    row = OpportunityModel(
        title=program['title'], program=program['name'], organizer=program['organizer'], kind='volunteering',
        country='Azərbaycan', city=program['city'], is_online=program['online'], interests=program['interests'],
        deadline=program['deadline'] or OPEN_ENDED, start_date=program['start_date'], end_date=program['end_date'],
        costs=program['costs'], url=program['url'], description=describe(program, checked), published=True,
    ).to_supabase_dict()
    return {key: row[key] for key in COLUMNS}


def plan(data, rows, today):
    """What to write: new rows, changed columns by row id, and ids of rows to close."""
    insert, update, close = [], [], []
    live = {}
    for row in rows:
        if row['deadline'] >= today.isoformat():
            live.setdefault(url_key(row['url']), row)
    for program in data['programs']:
        row = live.get(url_key(program['url']))
        accepts = program['status'] == 'rolling' or (program['status'] == 'open' and program['deadline'] >= today.isoformat())
        if not accepts:
            if row:
                close.append(row['id'])
            continue
        want = to_row(program, data['checked'])
        if not row:
            insert.append({**want, 'published': True})
            continue
        changed = {key: value for key, value in want.items() if row.get(key) != value}
        # A draft that the daily collection made of the same page becomes the real thing.
        if not row.get('published'):
            changed['published'] = True
        if changed:
            update.append((row['id'], changed))
    return insert, update, close


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--dry-run', action='store_true', help='show what would change, write nothing')
    args = parser.parse_args(argv)

    data = json.loads(FILE.read_text(encoding='utf-8'))
    wrong = problems(data)
    if wrong:
        print('\n'.join(f'::error::{w}' for w in wrong))
        return 1

    from .db import DatabaseClient
    db = DatabaseClient()
    if not db.client and not args.dry_run:
        print('::error::SUPABASE_URL və SUPABASE_SERVICE_ROLE_KEY tapılmadı.')
        return 1
    rows = []
    while db.client:
        page = db.client.table('opportunities').select('*').order('id').range(len(rows), len(rows) + 999).execute().data
        rows.extend(page)
        if len(page) < 1000:
            break

    today = baku_today()
    insert, update, close = plan(data, rows, today)
    if not args.dry_run:
        table = lambda: db.client.table('opportunities')  # noqa: E731
        if insert:
            table().insert(insert).execute()
        for row_id, changed in update:
            table().update(changed).eq('id', row_id).execute()
        if close:
            table().update({'deadline': (today - timedelta(days=1)).isoformat()}).in_('id', close).execute()
    names = {row['id']: row['title'] for row in rows}
    print(('Sınaq, heç nə yazılmadı. ' if args.dry_run else '') + f'Yeni: {len(insert)}, dəyişən: {len(update)}, bağlanan: {len(close)}')
    for row in insert:
        print(f"  + {row['title']} ({row['deadline']})")
    for row_id, changed in update:
        print(f"  ~ {names[row_id]}: {', '.join(changed)}")
    for row_id in close:
        print(f'  - {names[row_id]}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
