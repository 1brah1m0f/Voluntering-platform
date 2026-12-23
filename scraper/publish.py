"""Auto-publish rules, duplicate keys and cleaning of untrusted scraped text."""
from datetime import date, timedelta
import html
import re
from urllib.parse import urlsplit

EMAIL = re.compile(r'\S+@\S+\.\w+')
PHONE = re.compile(r'(?<!\w)(?:\+|00)\d[\d\s()/-]{7,}\d')
# Real calls close within a year; a later date is usually a placeholder.
MAX_DAYS_AHEAD = 366


def clean_text(value, limit):
    """Plain text only: no tags, entities, control characters, personal contacts; bounded length."""
    text = html.unescape(html.unescape(str(value or '')))
    text = re.sub(r'<(script|style)\b.*?</\1\s*>', ' ', text, flags=re.I | re.S)
    text = re.sub(r'<!--.*?-->|</?[a-zA-Z][^>]*>', ' ', text, flags=re.S)
    text = PHONE.sub('', EMAIL.sub('', text))
    # Drops control and invisible/bidirectional formatting characters.
    text = ' '.join(''.join(c if c.isprintable() else ' ' for c in text).split())
    if len(text) <= limit:
        return text
    cut = text[:limit - 1]
    sentence = max(cut.rfind('. '), cut.rfind('! '), cut.rfind('? '))
    return cut[:sentence + 1] if sentence > limit // 2 else cut.rsplit(' ', 1)[0] + '…'


def safe_url(url):
    """The URL if it is a plain public https address, otherwise None."""
    try:
        parsed = urlsplit(url or '')
        ok = (parsed.scheme == 'https' and '.' in (parsed.hostname or '') and not parsed.username
              and parsed.port in (None, 443) and not re.search(r'[\s<>"\'\\]', url))
    except ValueError:
        return None
    return url if ok else None


def url_key(url):
    """Same call, same key, even if its slug, language, query or www prefix changes."""
    parsed = urlsplit(url or '')
    host = (parsed.hostname or '').removeprefix('www.')
    path = parsed.path.rstrip('/')
    salto = re.search(r'/training/[^/]*\.(\d+)$', path)
    if host == 'salto-youth.net' and salto:
        return f'salto:{salto.group(1)}'
    esc = re.search(r'/solidarity/(?:opportunity|placement)/(\d+)', path)
    if host == 'youth.europa.eu' and esc:
        return f'esc:{esc.group(1)}'
    return host + path


def title_key(title, deadline):
    return re.sub(r'\W+', '', title or '').casefold() + '|' + str(deadline)


def draft_reason(opportunity, raw, entry, eligibility, today=None):
    """Why this item may not be published without a person; None when every rule holds."""
    today = today or date.today()
    facts = raw.facts
    if not entry.get('trusted'):
        return 'Mənbə avtomatik dərc üçün etibarlı işarələnməyib'
    if eligibility != 'eligible' or not facts.get('eligibility_proof'):
        return 'Azərbaycan uyğunluğu mətndə açıq sübut olunmayıb'
    try:
        deadline = date.fromisoformat(facts.get('deadline') or '')
    except ValueError:
        return 'Son tarix strukturlu sahədən oxunmayıb'
    if deadline.isoformat() != opportunity.deadline or deadline <= today:
        return 'Son tarix gələcəkdə deyil'
    if deadline > today + timedelta(days=MAX_DAYS_AHEAD):
        return 'Son tarix bir ildən uzaqdır'
    host = (urlsplit(opportunity.url).hostname or '').removeprefix('www.')
    if not safe_url(opportunity.url) or host != urlsplit(entry['url']).hostname.removeprefix('www.'):
        return 'Link mənbənin rəsmi https ünvanı deyil'
    if len(opportunity.title) < 8 or len(facts.get('excerpt') or '') < 40:
        return 'Başlıq və ya təsvir çatışmır'
    if not facts.get('for_youth', True):
        return 'Gənclər üçün olduğu mətndən görünmür'
    return None
