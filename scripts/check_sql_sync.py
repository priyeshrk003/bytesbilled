#!/usr/bin/env python3
"""Check that sql/compute.sql and sql/storage.sql match the SQL blocks embedded in index.html.

index.html is the source of truth: the page shows the queries from its two
<script type="text/plain"> blocks (ids sqlCompute and sqlStorage). The files in
sql/ are copies of those blocks, with a short header comment added at the top.
This script fails (exit code 1) if a file has drifted from its block.

Usage: python3 scripts/check_sql_sync.py   (run from anywhere in the repo)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PAIRS = [("sqlCompute", "sql/compute.sql"), ("sqlStorage", "sql/storage.sql")]


def embedded_block(html: str, block_id: str) -> str:
    pattern = r'<script type="text/plain" id="%s">\n(.*?)\n</script>' % re.escape(block_id)
    matches = re.findall(pattern, html, re.S)
    if len(matches) != 1:
        raise LookupError(f"expected exactly one <script type=\"text/plain\" id=\"{block_id}\"> block, found {len(matches)}")
    return matches[0]


def strip_header(text: str) -> str:
    """Drop the leading run of '--' comment lines and blank lines that comes
    before the query's own first line ('-- BytesBilled ... export. Read-only')."""
    lines = text.split("\n")
    i = 0
    while i < len(lines) and (lines[i].strip() == "" or lines[i].lstrip().startswith("--")):
        if re.match(r"-- BytesBilled \w+ export\. Read-only", lines[i]):
            break
        i += 1
    return "\n".join(lines[i:])


def main() -> int:
    html = (ROOT / "index.html").read_text(encoding="utf-8")
    ok = True
    for block_id, rel in PAIRS:
        try:
            block = embedded_block(html, block_id)
        except LookupError as e:
            print(f"FAIL {rel}: {e}")
            ok = False
            continue
        path = ROOT / rel
        if not path.exists():
            print(f"FAIL {rel}: file is missing")
            ok = False
            continue
        body = strip_header(path.read_text(encoding="utf-8"))
        if body.rstrip("\n") == block.rstrip("\n"):
            print(f"OK   {rel} matches the #{block_id} block in index.html")
            continue
        ok = False
        print(f"FAIL {rel} differs from the #{block_id} block in index.html")
        import difflib
        for line in difflib.unified_diff(block.splitlines(), body.rstrip("\n").splitlines(),
                                         fromfile=f"index.html#{block_id}", tofile=rel, lineterm=""):
            print("  " + line)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
