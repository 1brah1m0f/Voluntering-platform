"""Readable run summary: a Markdown file, also shown on the GitHub Actions run page."""
import os
import re

LABELS = {'published': 'Dərc', 'draft': 'Qaralama', 'deferred': 'Növbəti icraya', 'review': 'Yoxlama', 'excluded': 'Uyğun deyil',
          'expired': 'Vaxtı keçib', 'failed': 'Yazılmadı', 'duplicate': 'Təkrar', 'program': 'Proqram səhifəsi'}
MAX_ROWS = 60


def plain(value, limit=140):
    """Scraped text must not become Markdown, HTML or a table break in the report."""
    text = ' '.join(str(value or '').split())[:limit]
    return re.sub(r'[\\`*_\[\]<>|#!&@]', lambda m: f'&#{ord(m.group())};', text)


def write_summary(path, summary, sources, decisions, warning=None):
    lines = ['## Könüllülük scraper-i' + (' (sınaq, bazaya yazılmadı)' if summary['dry_run'] else ''), '']
    if warning:
        lines += [f'> **Diqqət:** {warning}', '']
    lines += [f"Avtomatik dərc: **{'açıq' if summary['auto_publish'] else 'bağlı'}** · dərc {summary['published']} · qaralama {summary['drafts']} · yoxlama {summary['needs_review']} · uyğun deyil {summary['excluded']} · vaxtı keçib {summary['expired']}", '',
              '| Mənbə | Vəziyyət | Tapıldı | ' + ' | '.join(LABELS.values()) + ' | Səbəb |',
              '| --- | --- |' + ' ---: |' * (len(LABELS) + 1) + ' --- |']
    active = [source for source in sources if source['status'] != 'manual']
    for source in active:
        outcomes = [d['outcome'] for d in decisions if d['source'] == source['id']] + ['duplicate'] * source['already_known']
        numbers = ' | '.join(str(outcomes.count(outcome)) for outcome in LABELS)
        lines.append(f"| {plain(source['id'])} | {source['status']} | {source['items'] + source['already_known']} | {numbers} | {plain(source.get('reason'))} |")
    lines += ['', f"Avtomatik oxunmayan (manual) mənbə: {len(sources) - len(active)}", '']
    order = list(LABELS)
    listed = sorted((d for d in decisions if d['outcome'] not in ('duplicate', 'program')), key=lambda d: order.index(d['outcome']))
    if listed:
        lines += ['| Nəticə | Mənbə | Elan | Səbəb |', '| --- | --- | --- | --- |']
        lines += [f"| {LABELS[d['outcome']]} | {plain(d['source'])} | {plain(d['title'])} | {plain(d['reason'])} |" for d in listed[:MAX_ROWS]]
        if len(listed) > MAX_ROWS:
            lines += ['', f'Daha {len(listed) - MAX_ROWS} elan `decisions.json` faylındadır.']
    text = '\n'.join(lines) + '\n'
    path.write_text(text, encoding='utf-8')
    if os.getenv('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as handle:
            handle.write(text)
