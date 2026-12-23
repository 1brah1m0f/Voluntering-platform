import json
import os
import re
from datetime import datetime
from typing import List, Optional

from .models import OpportunityModel, ScrapedRawItem, VALID_INTERESTS
from .dates import stated_deadline
from .publish import clean_text

# Shown as ‘Mənbə: …’; SALTO, the EU portal and Edumap ask to be credited.
SOURCE_NAMES = {"salto": "SALTO-Youth", "esc": "European Youth Portal", "euneighbours": "EU NEIGHBOURS east", "edumap": "Edumap.az"}


class OpportunityNormalizer:
    """Transforms raw scraped text/HTML into a standardized Openly OpportunityModel."""

    def __init__(self, gemini_api_key: Optional[str] = None, model_name: Optional[str] = None, use_ai: bool = False):
        self.api_key = (gemini_api_key or os.getenv("GEMINI_API_KEY")) if use_ai else None
        self.model_name = model_name or os.getenv("GEMINI_MODEL", "gemini-2.5-flash-lite")

    def normalize(self, raw: ScrapedRawItem) -> OpportunityModel:
        """Structured facts first, then local rules; Gemini requires explicit use_ai=True."""
        if raw.facts:
            return self._from_facts(raw)
        if self.api_key:
            try:
                result = self._gemini_extract(raw)
                if result:
                    return result
            except Exception as e:
                print(f"[normalizer] Gemini extraction failed for '{raw.raw_title}': {e}. Falling back to heuristics.")

        return self._heuristic_extract(raw)

    def _gemini_extract(self, raw: ScrapedRawItem) -> Optional[OpportunityModel]:
        """Uses Google Gemini API to extract structured fields."""
        import importlib
        try:
            genai_mod = importlib.import_module("google.genai")
            client = genai_mod.Client(api_key=self.api_key)
            use_new_sdk = True
        except ImportError:
            try:
                genai_legacy = importlib.import_module("google.generativeai")
                genai_legacy.configure(api_key=self.api_key)
                client = genai_legacy.GenerativeModel(self.model_name)
                use_new_sdk = False
            except ImportError:
                print("[normalizer] Neither 'google-genai' nor 'google-generativeai' installed.")
                return None

        prompt = f"""
You are an expert parser for Openly (a volunteering and youth exchange platform).
Extract structured opportunity details from this raw webpage text into a valid JSON object.

Allowed 'kind': ["youth_exchange", "training", "volunteering", "seminar", "online", "other"]
Allowed 'costs': ["full", "partial", "none", "unknown"]
Allowed 'interests' (subset of): {VALID_INTERESTS}
Format for dates: YYYY-MM-DD.

Input URL: {raw.source_url}
Raw Title: {raw.raw_title}

Raw Content Snippet:
{raw.raw_text[:4000]}

Respond ONLY with a JSON object in this exact schema:
{{
  "title": "Clean, concise title (max 160 chars)",
  "program": "e.g. SALTO-Youth, Erasmus+, or European Solidarity Corps",
  "organizer": "Organizing entity",
  "kind": "training",
  "country": "Country name in English or Azerbaijani",
  "city": "City name if known",
  "is_online": false,
  "interests": ["selected", "interests"],
  "deadline": "YYYY-MM-DD",
  "start_date": "YYYY-MM-DD or null",
  "end_date": "YYYY-MM-DD or null",
  "costs": "full",
  "url": "{raw.source_url}",
  "description": "Clear 2-3 sentence overview of this opportunity."
}}
"""
        raw_json_str = ""
        if use_new_sdk:
            resp = client.models.generate_content(
                model=self.model_name,
                contents=prompt,
            )
            raw_json_str = resp.text
        else:
            resp = client.generate_content(prompt)
            raw_json_str = resp.text

        # Extract JSON from markdown fences if any
        json_match = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", raw_json_str, re.DOTALL)
        if json_match:
            clean_json = json_match.group(1)
        else:
            clean_json = raw_json_str.strip()

        data = json.loads(clean_json)
        data["published"] = False  # Always draft
        return OpportunityModel(**data)

    def _interests(self, text: str) -> List[str]:
        keywords = {
            "environment": r"climate|green|environment\w*|ecolog\w*|nature|sustainab\w*|ekolog\w*",
            "digital": r"digital|ai|media|tech\w*|coding|cyber\w*|rəqəmsal",
            "inclusion": r"inclusi\w*|disabilit\w*|deaf|diversity|minorit\w*|special needs|inklüziv\w*",
            "education": r"education\w*|learning|pedagog\w*|training|youth work\w*|fellowship|school|təhsil\w*|təlim\w*",
            "human_rights": r"human rights|equality|democra\w*|justice|activism|civic",
            "culture_arts": r"cultur\w*|arts?|music|theatre|heritage|mədəni\w*",
            "sports": r"sports?|outdoor|fitness|idman\w*",
            "health": r"health\w*|well-?being|səhiyyə",
            "entrepreneurship": r"business|entrepreneur\w*|startups?|sahibkar\w*",
            "peace": r"peace\w*|dialogue|solidarity",
        }
        found = {interest: len(re.findall(rf"\b(?:{pattern})\b", text, re.IGNORECASE)) for interest, pattern in keywords.items()}
        ranked = sorted((i for i in found if found[i]), key=lambda i: -found[i])
        return ranked[:4] or ["education"]

    def _from_facts(self, raw: ScrapedRawItem) -> OpportunityModel:
        """Builds the draft from fields the source states itself; nothing is guessed."""
        facts = raw.facts
        title = clean_text(raw.raw_title, 160)
        place = "Onlayn" if facts.get("is_online") else ", ".join(filter(None, [facts.get("city"), facts.get("country")]))
        when = " – ".join(dict.fromkeys(".".join(reversed(day.split("-"))) for day in (facts.get("start_date"), facts.get("end_date")) if day))
        source = SOURCE_NAMES.get(raw.source_name, raw.source_program)
        parts = [
            f"Yer: {place}." if place else "",
            f"Tarix: {when}." if when else "",
            facts.get("excerpt", ""),
            f"Mənbə: {source}.",
        ]
        return OpportunityModel(
            title=title,
            program=clean_text(raw.source_program, 60),
            organizer=clean_text(facts.get("organizer"), 120),
            kind=facts.get("kind", "other"),
            country=clean_text(facts.get("country"), 60),
            city=clean_text(facts.get("city"), 60),
            is_online=bool(facts.get("is_online")),
            interests=self._interests(f"{title} {raw.raw_text}"),
            deadline=facts["deadline"],
            start_date=facts.get("start_date"),
            end_date=facts.get("end_date"),
            costs=facts.get("costs", "unknown"),
            url=raw.source_url,
            description=" ".join(part for part in parts if part),
            published=False,
        )

    def _heuristic_extract(self, raw: ScrapedRawItem) -> OpportunityModel:
        """Regex and rule-based heuristic extraction when AI is unavailable."""
        text = raw.raw_text

        # Detect deadline (e.g. "Application deadline: 25 October 2026" or "Deadline: 2026-10-25")
        deadline = stated_deadline(text)
        if not deadline:
            raise ValueError("No stated application deadline; manual review required")

        # Detect country / venue
        country_match = re.search(r"(?:Venue|Location|Country)[\s:]+([A-Za-z\s]+)", text, re.IGNORECASE)
        country = country_match.group(1).strip() if country_match else ""

        # Online detection
        is_online = False
        lower_country = country.lower()
        lower_title = raw.raw_title.lower()
        if any(w in lower_country for w in ("online", "zoom", "virtual", "internet")) or any(w in lower_title for w in ("webinar", "online course", "virtual")):
            is_online = True
            country = ""
        elif not country:
            if "online" in text[:600].lower() or "zoom" in text[:600].lower():
                is_online = True
            else:
                country = "Azərbaycan" if raw.source_scope == "local" else "Beynəlxalq"

        # Provider metadata must not label every new source as SALTO.
        program = raw.source_program or ("Youth Opportunities" if raw.source_name == "youthop" else "SALTO-Youth")
        organizer = ""  # An aggregator is not necessarily the organising institution.
        if "Erasmus+" in text:
            program = "Erasmus+"
        elif "European Solidarity Corps" in text:
            program = "European Solidarity Corps"
        if raw.source_scope == 'local' and not country and not is_online:
            country = 'Azərbaycan'

        # Detect kind
        kind = "training" if raw.source_name in ("salto", "youthop") else "volunteering"
        if is_online and ("webinar" in lower_title or "online" in lower_title):
            kind = "online"
        elif "youth exchange" in lower_title or "mübadilə" in lower_title:
            kind = "youth_exchange"
        elif "volunteer" in lower_title or "volunteering" in lower_title:
            kind = "volunteering"
        elif "fellowship" in lower_title or "fellow" in lower_title:
            kind = "youth_exchange"
        elif "seminar" in lower_title or "conference" in lower_title:
            kind = "seminar"

        # Detect costs
        costs = "unknown"
        if re.search(r"(100%|fully funded|travel costs are covered|accommodation and food|tam qarşılanır)", text, re.IGNORECASE):
            costs = "full"
        elif re.search(r"(participation fee|partially funded|qismən)", text, re.IGNORECASE):
            costs = "partial"

        interests = self._interests(text)

        # Clean title to fit within 160 characters
        clean_title = re.sub(r"\s+", " ", raw.raw_title).strip()
        if len(clean_title) > 160:
            clean_title = clean_title[:157] + "..."

        # Description cleanup: remove common breadcrumbs and navigation text
        clean_body = re.sub(r"(SALTO-YOUTH\s*-\s*European Training Calendar.*?(?:newsletter|priorities)|About SALTO.*?Humans of SALTO)", "", text, flags=re.IGNORECASE | re.DOTALL)
        clean_desc = re.sub(r"\s+", " ", clean_body).strip()
        if not clean_desc or len(clean_desc) < 30:
            clean_desc = f"{clean_title} - {program} çərçivəsində beynəlxalq gənclər imkanı."
        else:
            clean_desc = clean_desc[:800]

        return OpportunityModel(
            title=clean_title,
            program=program,
            organizer=organizer,
            kind=kind,
            country=country[:60],
            city="",
            is_online=is_online,
            interests=interests,
            deadline=deadline,
            costs=costs,
            url=raw.source_url,
            description=clean_desc,
            published=False,
        )

    def _find_date(self, text: str, pattern: str) -> Optional[str]:
        match = re.search(pattern, text, re.IGNORECASE)
        if not match:
            return None
        date_str = match.group(1).strip()
        # Try various date formats
        for fmt in ("%d %B %Y", "%d %b %Y", "%Y-%m-%d", "%d.%m.%Y", "%d/%m/%Y"):
            try:
                # Remove ordinal suffixes like 15th, 1st
                clean_date = re.sub(r"(\d+)(?:st|nd|rd|th)", r"\1", date_str)
                # Take first 3-4 words max
                snippet = " ".join(clean_date.split()[:3])
                dt = datetime.strptime(snippet, fmt)
                return dt.strftime("%Y-%m-%d")
            except Exception:
                continue
        return None
