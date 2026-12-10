#!/usr/bin/env python3
"""Checks that every translation file covers the user-facing strings in Sources. Pass --keys to list them."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LITERAL = r'"((?:[^"\\]|\\.)*)"'
# Views and modifiers whose first string literal SwiftUI looks up as a translation key.
VIEWS = "Text|Toggle|Button|Picker|Section|LabeledContent|ColorPicker|TextField|Label|Menu|Window|Link"
MODIFIERS = "navigationTitle|help|accessibilityLabel|alert|confirmationDialog"
PATTERNS = [
    rf"\btr\({LITERAL}\)",
    rf"\b(?:{VIEWS})\(\s*{LITERAL}",
    rf"\.(?:{MODIFIERS})\({LITERAL}",
    r'\btitle: "([^"\\]*)"',
    rf"\bcase \w+ = {LITERAL}",
]


def normalize(key):
    """Makes Swift interpolations and format specifiers compare equal."""
    key = re.sub(r"\\\((?:[^()]|\([^()]*\))*\)", "%", key)
    key = re.sub(r"%(?:\d+\$)?(?:lld|ld|d|@)", "%", key)
    return key.replace('\\"', '"')


def source_keys():
    keys = set()
    for path in sorted((ROOT / "Sources").rglob("*.swift")):
        text = path.read_text()
        for pattern in PATTERNS:
            keys.update(re.findall(pattern, text))
        for terms in re.findall(r"searchTerms: \[(.*?)\]", text, re.S):
            keys.update(re.findall(LITERAL, terms))
    return {normalize(key) for key in keys if re.search(r"[A-Za-z]", key)}


def translated_keys(path):
    return {normalize(key) for key in re.findall(rf"^{LITERAL} = ", path.read_text(), re.M)}


def main():
    wanted = source_keys()
    if "--keys" in sys.argv:
        print("\n".join(sorted(wanted)))
        return 0
    failed = False
    for path in sorted((ROOT / "Support/Localization").glob("*.lproj/Localizable.strings")):
        if path.parent.name == "en.lproj":
            continue
        have = translated_keys(path)
        for label, keys in (("missing", wanted - have), ("unused", have - wanted)):
            for key in sorted(keys):
                failed = True
                print(f"{path.parent.name}: {label}: {key}")
    return 1 if failed else 0


sys.exit(main())
