#!/usr/bin/env python3
"""Generate the bundled QML-friendly emoji catalog and multilingual search index.

The emoji catalog comes from Emote's static/emojis.csv. Multilingual search
keywords come from Unicode CLDR's common/annotations and common/annotationsDerived
files, using the same locale codes as the plugin's UI translations (see
translations/).
"""

import argparse
import csv
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / "data" / "emojis.csv"
OUTPUT = ROOT / "emoji-data.js"
I18N_DIR = ROOT / "i18n"
CACHE_DIR = Path(__file__).resolve().parent / ".cldr-cache"

CLDR_BASE_URL = (
    "https://raw.githubusercontent.com/unicode-org/cldr/main/common"
)
# Derived annotations carry the localized names of flag and other generated
# sequences (for example "Flagge: Deutschland" for 🇩🇪), which plain
# annotations do not. Both layers are merged into a single keyword list.
CLDR_ANNOTATION_DIRS = ("annotations", "annotationsDerived")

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

SEARCH_LOCALE_LABELS = {
    "ar": "العربية (ar)",
    "bg": "Български (bg)",
    "de": "Deutsch (de)",
    "es": "Español (es)",
    "fa": "فارسی (fa)",
    "fr": "Français (fr)",
    "he": "עברית (he)",
    "hu": "Magyar (hu)",
    "it": "Italiano (it)",
    "ja": "日本語 (ja)",
    "ko": "한국어 (ko)",
    "nl": "Nederlands (nl)",
    "pl": "Polski (pl)",
    "pt": "Português (pt)",
    "ru": "Русский (ru)",
    "sv": "Svenska (sv)",
    "tr": "Türkçe (tr)",
    "uk": "Українська (uk)",
    "vi": "Tiếng Việt (vi)",
    "zh_CN": "简体中文 (zh_CN)",
    "zh_TW": "繁體中文 (zh_TW)",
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


def cached_annotation_files(cldr_locale):
    """Return the cache paths for one locale, in merge order."""
    return [CACHE_DIR / f"{directory}-{cldr_locale}.xml" for directory in CLDR_ANNOTATION_DIRS]


def missing_cached_locales():
    """CLDR locales that have no complete cache and cannot be built offline."""
    missing = []
    for cldr_locale in sorted(set(I18N_LOCALES.values())):
        if not all(path.exists() and path.stat().st_size > 0 for path in cached_annotation_files(cldr_locale)):
            missing.append(cldr_locale)
    return missing


def load_annotation_xml(cldr_locale, offline=False):
    """Return {cp: [lowercased keyword, ...]} for one CLDR locale.

    Keywords from annotations and annotationsDerived are merged per code point.
    """
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    annotations = {}

    for directory, path in zip(CLDR_ANNOTATION_DIRS, cached_annotation_files(cldr_locale)):
        if not path.exists() or path.stat().st_size == 0:
            if offline:
                print(f"  skipping uncached CLDR file: {directory}/{cldr_locale}.xml")
                continue
            url = f"{CLDR_BASE_URL}/{directory}/{cldr_locale}.xml"
            print(f"  downloading CLDR annotations: {directory}/{cldr_locale}.xml")
            request = Request(url, headers={"User-Agent": "emojiPicker-catalog-builder/1.0"})
            with urlopen(request, timeout=60) as response:
                tmp_path = path.with_suffix(".xml.tmp")
                tmp_path.write_bytes(response.read())
                tmp_path.replace(path)

        root = ET.parse(path).getroot()
        for element in root.iter("annotation"):
            cp = element.get("cp")
            text = element.text or ""
            words = {part.strip().lower() for part in text.split("|") if part.strip()}
            if cp and words:
                annotations.setdefault(cp, set()).update(words)

    return {cp: sorted(values) for cp, values in annotations.items()}


def build_localized_indexes(emojis, offline=False):
    """Map each UI locale to {emoji: "space separated translated keywords"}."""
    annotations = {}
    for cldr_locale in sorted(set(I18N_LOCALES.values())):
        annotations[cldr_locale] = load_annotation_xml(cldr_locale, offline)

    by_locale = {}
    for ui_locale, cldr_locale in I18N_LOCALES.items():
        cldr_map = annotations.get(cldr_locale, {})
        locale_index = {}
        for emoji, cp in emojis.items():
            words = cldr_map.get(cp)
            if words:
                locale_index[emoji] = " ".join(words)
        by_locale[ui_locale] = locale_index
    return by_locale


def parse_args():
    parser = argparse.ArgumentParser(description="Build emoji catalog and per-locale search files.")
    parser.add_argument(
        "--offline",
        action="store_true",
        help="Require a populated .cldr-cache/ instead of downloading CLDR XML files.",
    )
    return parser.parse_args()


def main():
    args = parse_args()
    offline = args.offline
    if offline:
        missing = missing_cached_locales()
        if missing:
            # Never overwrite committed data with a partial index built from a
            # cold cache; fail before either output file is touched.
            print(
                "error: --offline requires a populated cache for every CLDR locale; "
                "missing: " + ", ".join(missing),
                file=sys.stderr,
            )
            print(
                "hint: run the generator once with network access to populate "
                f"{CACHE_DIR}",
                file=sys.stderr,
            )
            return 1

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

    by_locale = build_localized_indexes(emojis, offline)

    search_locales = [
        {"code": code, "label": SEARCH_LOCALE_LABELS[code]}
        for code in sorted(I18N_LOCALES)
    ]
    output = "// Generated by scripts/build_catalog.py from Emote's static/emojis.csv.\n"
    output += "var entries = " + json.dumps(entries, ensure_ascii=False, separators=(",", ":")) + ";\n"
    output += "var categories = " + json.dumps(CATEGORY_NAMES, ensure_ascii=False, separators=(",", ":")) + ";\n"
    output += "var searchLocales = " + json.dumps(search_locales, ensure_ascii=False, separators=(",", ":")) + ";\n"
    output += "function getEntries() { return entries; }\n"
    output += "function getCategories() { return categories; }\n"
    output += "function getSearchLocales() { return searchLocales; }\n"
    OUTPUT.write_text(output, encoding="utf-8")
    print(f"Generated {len(entries)} emoji entries ({sum(1 for e in entries if 'variants' in e)} with skin variants)")

    I18N_DIR.mkdir(parents=True, exist_ok=True)
    for stale in I18N_DIR.glob("*.json"):
        if stale.stem not in I18N_LOCALES:
            stale.unlink()

    total_entries = 0
    for ui_locale in sorted(I18N_LOCALES):
        locale_path = I18N_DIR / f"{ui_locale}.json"
        locale_data = by_locale.get(ui_locale, {})
        locale_path.write_text(
            json.dumps(locale_data, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )
        total_entries += len(locale_data)

    print(f"Generated {len(I18N_LOCALES)} locale files under {I18N_DIR.name}/ ({total_entries} emoji entries)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
