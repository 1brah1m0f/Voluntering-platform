"""Country names exactly as the app spells them (src/app/taxonomy.ts, src/app/geo.ts)."""

# European Youth Portal codes: Greece is EL (GR also accepted), the United Kingdom UK/GB.
BY_CODE = {
    'AL': 'Albaniya', 'AM': 'Ermənistan', 'AT': 'Avstriya', 'AZ': 'Azərbaycan', 'BA': 'Bosniya',
    'BE': 'Belçika', 'BG': 'Bolqarıstan', 'CH': 'İsveçrə', 'CY': 'Kipr', 'CZ': 'Çexiya', 'DE': 'Almaniya',
    'DK': 'Danimarka', 'EE': 'Estoniya', 'EL': 'Yunanıstan', 'GR': 'Yunanıstan', 'ES': 'İspaniya', 'FI': 'Finlandiya',
    'FR': 'Fransa', 'GB': 'Böyük Britaniya', 'UK': 'Böyük Britaniya', 'GE': 'Gürcüstan', 'HR': 'Xorvatiya',
    'HU': 'Macarıstan', 'IE': 'İrlandiya', 'IS': 'İslandiya', 'IT': 'İtaliya', 'LI': 'Lixtenşteyn', 'LT': 'Litva',
    'LU': 'Lüksemburq', 'LV': 'Latviya', 'MD': 'Moldova', 'ME': 'Monteneqro', 'MK': 'Şimali Makedoniya', 'MT': 'Malta',
    'NL': 'Niderland', 'NO': 'Norveç', 'PL': 'Polşa', 'PT': 'Portuqaliya', 'RO': 'Rumıniya', 'RS': 'Serbiya',
    'SE': 'İsveç', 'SI': 'Sloveniya', 'SK': 'Slovakiya', 'TR': 'Türkiyə', 'UA': 'Ukrayna',
}
BY_ENGLISH = {
    'albania': 'AL', 'armenia': 'AM', 'austria': 'AT', 'azerbaijan': 'AZ', 'bosnia and herzegovina': 'BA', 'belgium': 'BE',
    'belgium - de': 'BE', 'belgium - fl': 'BE', 'belgium - fr': 'BE', 'bulgaria': 'BG', 'switzerland': 'CH', 'cyprus': 'CY',
    'czech republic': 'CZ', 'czechia': 'CZ', 'germany': 'DE', 'denmark': 'DK', 'estonia': 'EE', 'greece': 'EL', 'spain': 'ES',
    'finland': 'FI', 'france': 'FR', 'united kingdom': 'UK', 'georgia': 'GE', 'croatia': 'HR', 'hungary': 'HU', 'ireland': 'IE',
    'iceland': 'IS', 'italy': 'IT', 'liechtenstein': 'LI', 'lithuania': 'LT', 'luxembourg': 'LU', 'latvia': 'LV',
    'moldova': 'MD', 'montenegro': 'ME', 'republic of north macedonia': 'MK', 'north macedonia': 'MK', 'malta': 'MT',
    'netherlands': 'NL', 'the netherlands': 'NL', 'norway': 'NO', 'poland': 'PL', 'portugal': 'PT', 'romania': 'RO',
    'serbia': 'RS', 'sweden': 'SE', 'slovenia': 'SI', 'slovak republic': 'SK', 'slovakia': 'SK', 'türkiye': 'TR', 'turkey': 'TR',
    'ukraine': 'UA',
}


def country_name(value):
    """Azerbaijani name for a code or an English name; unknown values are kept as written."""
    value = ' '.join((value or '').split())
    return BY_CODE.get(value.upper()) or BY_CODE.get(BY_ENGLISH.get(value.casefold(), ''), value)
