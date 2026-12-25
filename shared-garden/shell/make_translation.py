#!/usr/bin/env python3
"""Writes text/<language>/all.json: every word of the app in one file, ready to translate.

Run from shared-garden/:  python3 shell/make_translation.py he
Words already translated are kept, new ones arrive in English, and ones no longer used are
dropped. Keep the {names} in braces as they are.
"""
import json
import pathlib
import sys


def main() -> int:
    if len(sys.argv) != 2 or not sys.argv[1].isalpha() or sys.argv[1] == "en":
        print(__doc__)
        return 1
    text = pathlib.Path(__file__).resolve().parent.parent / "text"
    target = text / sys.argv[1] / "all.json"
    done = json.loads(target.read_text(encoding="utf-8")) if target.exists() else {}
    out = {}
    for source in sorted((text / "en").glob("*.json")):
        for key, words in json.loads(source.read_text(encoding="utf-8")).items():
            full = key if source.name == "all.json" else f"{source.stem}.{key}"
            out[full] = done.get(full, words)
    target.parent.mkdir(exist_ok=True)
    target.write_text(json.dumps(out, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    print(f"{target}: {len(out)} texts")
    return 0


if __name__ == "__main__":
    sys.exit(main())
