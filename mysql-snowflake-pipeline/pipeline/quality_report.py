"""Summarises a dbt run into a Markdown data-quality report.

Reads `target/run_results.json` (written by `dbt build`) and lists every test with its status,
so CI can publish it as the job summary and reviewers see data-quality results at a glance.

    python -m pipeline.quality_report [--run-results dbt/target/run_results.json]
"""

import argparse
import json
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICON = {"pass": "✅", "success": "✅", "warn": "⚠️", "fail": "❌", "error": "❌", "skipped": "⏭️"}


@dataclass(frozen=True)
class NodeResult:
    unique_id: str
    status: str
    failures: int | None

    @property
    def kind(self) -> str:
        return self.unique_id.split(".", 1)[0]

    @property
    def name(self) -> str:
        return self.unique_id.rsplit(".", 1)[-1] if self.kind != "test" else self.unique_id.split(".")[2]


def parse(run_results: dict) -> list[NodeResult]:
    return [NodeResult(r["unique_id"], r["status"], r.get("failures")) for r in run_results["results"]]


def render(results: list[NodeResult]) -> str:
    models = [r for r in results if r.kind == "model"]
    tests = [r for r in results if r.kind == "test"]
    failed = [r for r in results if r.status in ("fail", "error")]
    warned = [t for t in tests if t.status == "warn"]

    lines = ["## Data quality report", ""]
    lines.append(f"**Models built:** {sum(m.status == 'success' for m in models)}/{len(models)} · "
                 f"**Tests passed:** {sum(t.status == 'pass' for t in tests)}/{len(tests)} · "
                 f"**Warnings:** {len(warned)} · **Failures:** {len(failed)}")
    lines += ["", "| Check | Status | Failing rows |", "|---|---|---|"]
    for t in sorted(tests, key=lambda r: (r.status == "pass", r.name)):
        lines.append(f"| `{t.name}` | {ICON.get(t.status, t.status)} {t.status} | {t.failures or 0} |")
    return "\n".join(lines)


def is_healthy(results: list[NodeResult]) -> bool:
    return not any(r.status in ("fail", "error") for r in results)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--run-results", type=Path, default=ROOT / "dbt" / "target" / "run_results.json")
    args = parser.parse_args()
    results = parse(json.loads(args.run_results.read_text(encoding="utf-8")))
    sys.stdout.reconfigure(encoding="utf-8")  # emoji status icons on Windows consoles
    print(render(results))
    return 0 if is_healthy(results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
