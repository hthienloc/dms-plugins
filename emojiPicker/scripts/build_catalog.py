#!/usr/bin/env python3
"""Generate the bundled QML-friendly emoji catalog and multilingual search index.

The emoji catalog comes from Emote's static/emojis.csv. Multilingual search
keywords come from Unicode CLDR's common/annotations, using the same locale
codes as the plugin's UI translations (see translations/).
"""

import csv
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / "data" / "emojis.csv"
OUTPUT = ROOT / "emoji-data.js"
I18N_OUTPUT = ROOT / "emoji-i18n-data.js"
CACHE_DIR = Path(__file__).resolve().parent / ".cldr-cache"

CLDR_BASE_URL = (
    "https://raw.githubusercontent.com/unicode-org/cldr/main/common/annotations"
)

# Plugin UI locale -> CLDR annotation locale.
# "eo" is intentionally omitted: CLDR does not publish Esperanto annotations,
# so that locale falls back to the English keywords in emoji-data.js.
I18N_LOCALES = {
    "ar": "ar",
    "bg": "bg",
    "de": "de",
    "es": "es",
    "fa": "fa",
    "fr": "fr",
    "he": "he",
    "hu": "hu",
    "it": "it",
    "ja": "ja",
    "ko": "ko",
    "nl": "nl",
    "pl": "pl",
    "pt": "pt",
    "ru": "ru",
    "sv": "sv",
    "tr": "tr",
    "uk": "uk",
    "vi": "vi",
    "zh_CN": "zh",  # CLDR "zh" is Simplified Chinese
    "zh_TW": "zh_Hant",
}

BLOCKED_GROUPS = {"component", "extras-openmoji", "extras-unicode"}
CATEGORY_NAMES = {
    "recent": "Recently Used",
    "smileys-people": "Smileys & People",
    "animals-nature": "Animals & Nature",
    "food-drink": "Food & Drink",
    "activities": "Activities",
    "travel-places": "Travel & Places",
    "objects": "Objects",
    "symbols": "Symbols",
    "flags": "Flags",
}


def keywords(row):
    values = []
    for field in ("annotation", "tags", "openmoji_tags"):
        values.extend(part.strip().lower() for part in row[field].split(","))
    return sorted({value for value in values if value})


def emoji_cp(emoji):
    """CLDR `cp` value: the emoji itself with U+FE0F variation selectors removed."""
    return emoji.replace("\uFE0F", "")


def load_annotation_xml(cldr_locale, offline=False):
    """Return {cp: [lowercased keyword, ...]} for one CLDR locale."""
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    path = CACHE_DIR / f"{cldr_locale}.xml"
    if not path.exists():
        if offline:
            print(f"  skipping uncached CLDR locale: {cldr_locale}")
            return {}
        url = f"{CLDR_BASE_URL}/{cldr_locale}.xml"
        print(f"  downloading CLDR annotations: {cldr_locale}")
        request = Request(url, headers={"User-Agent": "emojiPicker-catalog-builder/1.0"})
        with urlopen(request, timeout=60) as response:
            path.write_bytes(response.read())

    root = ET.parse(path).getroot()
    annotations = {}
    for element in root.iter("annotation"):
        cp = element.get("cp")
        text = element.text or ""
        words = {part.strip().lower() for part in text.split("|") if part.strip()}
        if cp and words:
            annotations.setdefault(cp, set()).update(words)
    return {cp: sorted(values) for cp, values in annotations.items()}


def build_localized_index(emojis, offline=False):
    """Map each bundled emoji to {ui_locale: [translated keywords]}."""
    annotations = {}
    for cldr_locale in sorted(set(I18N_LOCALES.values())):
        annotations[cldr_locale] = load_annotation_xml(cldr_locale, offline)

    localized = {}
    for emoji, cp in emojis.items():
        bucket = {}
        for ui_locale, cldr_locale in I18N_LOCALES.items():
            words = annotations.get(cldr_locale, {}).get(cp)
            if words:
                bucket[ui_locale] = words
        if bucket:
            localized[emoji] = bucket
    return localized


def main():
    offline = "--offline" in sys.argv
    if offline:
        missing = [
            loc
            for loc in set(I18N_LOCALES.values())
            if not (CACHE_DIR / f"{loc}.xml").exists()
        ]
        if missing:
            print(
                "Warning: --offline with no cache for: " + ", ".join(sorted(missing)),
                file=sys.stderr,
            )

    rows = []
    base_to_variants = {}
    with INPUT.open(encoding="utf-8", newline="") as source:
        for row in csv.DictReader(source):
            rows.append(row)
            st = row["skintone"]
            base = row["skintone_base_emoji"]
            if st in {"1", "2", "3", "4", "5"} and base:
                if base not in base_to_variants:
                    base_to_variants[base] = {}
                base_to_variants[base][int(st)] = row["emoji"]

    entries = []
    emojis = {}
    seen = set()
    for row in rows:
        group = row["group"]
        if group in BLOCKED_GROUPS or row["skintone"] or not row["emoji"]:
            continue
        category = "smileys-people" if group in {"smileys-emotion", "people-body"} else group
        if category not in CATEGORY_NAMES or row["emoji"] in seen:
            continue
        seen.add(row["emoji"])
        entry = {
            "emoji": row["emoji"],
            "name": row["annotation"].capitalize(),
            "keywords": keywords(row),
            "category": category,
        }
        if row["emoji"] in base_to_variants:
            ts = base_to_variants[row["emoji"]]
            entry["variants"] = [ts.get(i) for i in range(1, 6)]
        entries.append(entry)
        emojis[entry["emoji"]] = emoji_cp(entry["emoji"])

    output = "// Generated by scripts/build_catalog.py from Emote's static/emojis.csv.\n"
    output += "var entries = " + json.dumps(entries, ensure_ascii=False, separators=(",", ":")) + ";\n"
    output += "var categories = " + json.dumps(CATEGORY_NAMES, ensure_ascii=False, separators=(",", ":")) + ";\n"
    output += "function getEntries() { return entries; }\n"
    output += "function getCategories() { return categories; }\n"
    OUTPUT.write_text(output, encoding="utf-8")
    print(f"Generated {len(entries)} emoji entries ({sum(1 for e in entries if 'variants' in e)} with skin variants)")

    localized = build_localized_index(emojis, offline)
    i18n = (
        "// Generated by scripts/build_catalog.py from Unicode CLDR annotations.\n"
        "// CLDR data is licensed under Unicode-3.0. Maps emoji -> UI locale -> keywords.\n"
    )
    i18n += "var localizedKeywords = " + json.dumps(localized, ensure_ascii=False, separators=(",", ":")) + ";\n"
    i18n += "var supportedSearchLocales = " + json.dumps(sorted(I18N_LOCALES), ensure_ascii=False, separators=(",", ":")) + ";\n"
    i18n += "function getLocalizedKeywords() { return localizedKeywords; }\n"
    i18n += "function getSupportedSearchLocales() { return supportedSearchLocales; }\n"
    I18N_OUTPUT.write_text(i18n, encoding="utf-8")
    covered = sum(len(bucket) for bucket in localized.values())
    print(f"Generated multilingual index for {len(localized)} emojis ({covered} locale entries)")


if __name__ == "__main__":
    main()
