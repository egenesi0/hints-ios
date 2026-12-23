#!/usr/bin/env python3
"""Checks that every text of the app has a translation.

  scripts/check_strings.py              the catalog, and the texts that come from data
  scripts/check_strings.py build        also the texts Xcode found in the code while building into build/

Exits 1 and lists what is missing.
"""
import json
import re
import sys
from pathlib import Path

LANGUAGES = ["it"]
root = Path(__file__).resolve().parent.parent
resources = root / "App/Resources"
problems = []

SPECIFIER = re.compile(r"%(?:(\d+)\$)?(@|l*d|\.?\d*f)")


def specifiers(text):
    """The values a text takes, in order: "%2$@ and %1$lld" gives ["lld", "@"]."""
    found = [(int(place or index), kind) for index, (place, kind) in enumerate(SPECIFIER.findall(text), 1)]
    return [kind for _, kind in sorted(found)]


def values(localization):
    if "stringUnit" in localization:
        return [localization["stringUnit"]]
    return [form["stringUnit"] for form in localization["variations"]["plural"].values()]


catalog = {}
for path in sorted(resources.glob("*.xcstrings")):
    strings = json.loads(path.read_text())["strings"]
    if path.name == "Localizable.xcstrings":
        catalog = strings
    for key, entry in strings.items():
        for language in LANGUAGES:
            localization = entry.get("localizations", {}).get(language)
            if not localization:
                problems.append(f"{path.name}: no {language} for “{key}”")
                continue
            for unit in values(localization):
                if unit["state"] != "translated" or not unit["value"].strip():
                    problems.append(f"{path.name}: {language} is not finished for “{key}”")
                if path.name == "Localizable.xcstrings" and specifiers(unit["value"]) != specifiers(key):
                    problems.append(f"{path.name}: {language} has other values than “{key}”")

# Texts that are data, which Xcode can't see.
data = set()
for mood in json.loads((resources / "moods.json").read_text()):
    data |= {mood["title"], mood["subtitle"]}
data |= {card["mood"] for card in json.loads((resources / "demo_cards.json").read_text())["daily"]}
data |= set(re.findall(r'mood: "([^"]+)"', (root / "proxy/src/daily.ts").read_text()))
problems += [f"Not in the catalog: “{text}” (from data)" for text in sorted(data - catalog.keys())]

if len(sys.argv) > 1:
    code = set()
    for path in Path(sys.argv[1]).rglob("*.stringsdata"):
        for table in json.loads(path.read_text()).get("tables", {}).values():
            code |= {text["key"] for text in table}
    if not code:
        problems.append("Xcode wrote no .stringsdata files: is SWIFT_EMIT_LOC_STRINGS on?")
    # "%@%@" has nothing to translate.
    code = {key for key in code if re.search(r"[^\W\d_]", SPECIFIER.sub("", key))}
    problems += [f"Not in the catalog: “{key}” (from the code)" for key in sorted(code - catalog.keys())]
    # Either left over, or shown as plain text, and then it would stay in English.
    problems += [f"Not used by the code: “{key}”" for key in sorted(catalog.keys() - code - data)]
    for app in Path(sys.argv[1]).glob("Build/Products/*/*.app"):
        for language in LANGUAGES:
            if not (app / f"{language}.lproj/Localizable.strings").exists():
                problems.append(f"{app.name} has no {language}.lproj")

for problem in problems:
    print(f"::error::{problem}")
print(f"{len(catalog)} texts, {len(problems)} problems")
sys.exit(1 if problems else 0)
