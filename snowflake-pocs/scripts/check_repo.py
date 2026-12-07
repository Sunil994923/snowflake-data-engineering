"""Repository checks run in CI.

1. Every SQL script parses with sqlfluff's Snowflake dialect.
2. Every relative Markdown link points to an existing file.

    pip install sqlfluff
    python scripts/check_repo.py
"""

import re
import sys
from pathlib import Path

import sqlfluff
from sqlfluff.api.simple import APIParsingError

ROOT = Path(__file__).resolve().parent.parent

# Valid Snowflake statements the sqlfluff grammar doesn't support yet.
KNOWN_PARSER_GAPS = (re.compile(r"^\s*SHOW\s+DYNAMIC\s+TABLES", re.IGNORECASE),)


def check_sql() -> list[str]:
    problems = []
    for path in sorted((ROOT / "pocs").rglob("*.sql")):
        text = path.read_text(encoding="utf-8")
        lines = text.splitlines()
        try:
            sqlfluff.parse(text, dialect="snowflake")
        except APIParsingError as exc:
            for violation in exc.violations:
                line_no = violation.line_no
                line = lines[line_no - 1] if 0 < line_no <= len(lines) else ""
                if not any(p.match(line) for p in KNOWN_PARSER_GAPS):
                    problems.append(f"{path.relative_to(ROOT)}:{line_no}: {violation.desc()}")
    return problems


def check_links() -> list[str]:
    problems = []
    for md in sorted(ROOT.rglob("*.md")):
        if ".venv" in md.parts:
            continue
        for link in re.findall(r"\]\(([^)#\s]+)", md.read_text(encoding="utf-8")):
            if link.startswith(("http://", "https://", "mailto:")):
                continue
            if not (md.parent / link).exists():
                problems.append(f"{md.relative_to(ROOT)}: broken link {link}")
    return problems


def main() -> int:
    problems = check_sql() + check_links()
    for p in problems:
        print(p)
    print(f"{len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
