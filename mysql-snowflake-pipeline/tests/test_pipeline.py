import csv
import shutil
from pathlib import Path

import duckdb
import pytest
from dbt.cli.main import dbtRunner

from pipeline.load_raw import TABLES, load
from pipeline.quality_report import NodeResult, is_healthy, parse, render

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "raw"
DBT_DIR = ROOT / "dbt"


def csv_rows(table: str) -> int:
    with (DATA / f"{table}.csv").open(encoding="utf-8") as fh:
        return sum(1 for _ in fh) - 1


def run_dbt_build(db_path: Path, target_path: Path, monkeypatch) -> dict[str, str]:
    """Runs `dbt build` against the given DuckDB file and returns {node name: status}."""
    monkeypatch.setenv("DUCKDB_PATH", str(db_path))
    result = dbtRunner().invoke(["build", "--project-dir", str(DBT_DIR), "--profiles-dir", str(DBT_DIR),
                                 "--target-path", str(target_path), "--quiet"])
    assert result.result is not None, result.exception
    return {r.node.name: str(r.status) for r in result.result.results}


def test_load_raw_creates_all_tables(tmp_path):
    counts = load(tmp_path / "wh.duckdb", DATA)

    assert counts == {t: csv_rows(t) for t in TABLES}


def test_load_raw_fails_clearly_when_extract_missing(tmp_path):
    with pytest.raises(FileNotFoundError, match="customers.csv"):
        load(tmp_path / "wh.duckdb", tmp_path)


def test_pipeline_builds_and_all_quality_checks_pass(tmp_path, monkeypatch):
    db = tmp_path / "wh.duckdb"
    load(db, DATA)

    statuses = run_dbt_build(db, tmp_path / "target", monkeypatch)

    assert statuses and all(s in ("success", "pass") for s in statuses.values()), statuses
    # Same (default) config as dbt's in-process connection, which DuckDB requires.
    with duckdb.connect(str(db)) as con:
        raw_orders = con.execute("select count(*) from raw.orders").fetchone()[0]
        orders = con.execute("select count(*), count(distinct order_id) from analytics.fct_orders").fetchone()
    assert raw_orders > orders[0], "CDC updates should be collapsed to one row per order"
    assert orders[0] == orders[1]


def test_quality_checks_catch_bad_source_data(tmp_path, monkeypatch):
    bad = tmp_path / "raw"
    shutil.copytree(DATA, bad)
    with (bad / "order_items.csv").open("a", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh, lineterminator="\n")
        # Negative quantity on a real order, and a line pointing at an order that doesn't exist.
        extracted = "2026-10-01 00:00:00"
        writer.writerow([90001, 1, 1, -2, "10.00", "00000000-0000-0000-0000-000000000001", extracted])
        writer.writerow([90002, 99999, 1, 1, "10.00", "00000000-0000-0000-0000-000000000002", extracted])
    db = tmp_path / "wh.duckdb"
    load(db, bad)

    statuses = run_dbt_build(db, tmp_path / "target", monkeypatch)

    failed = {name for name, status in statuses.items() if status in ("fail", "error")}
    assert "assert_no_negative_amounts" in failed
    assert any(name.startswith("relationships_stg_order_items_order_id") for name in failed)


def test_quality_report_renders_and_flags_failures():
    run_results = {"results": [
        {"unique_id": "model.orders_analytics.fct_orders", "status": "success", "failures": None},
        {"unique_id": "test.orders_analytics.unique_fct_orders_order_id.abc", "status": "pass",
         "failures": 0},
        {"unique_id": "test.orders_analytics.assert_no_negative_amounts", "status": "fail", "failures": 3},
    ]}

    results = parse(run_results)
    report = render(results)

    assert results[1] == NodeResult("test.orders_analytics.unique_fct_orders_order_id.abc", "pass", 0)
    assert "**Models built:** 1/1" in report and "**Failures:** 1" in report
    assert "| `assert_no_negative_amounts` | ❌ fail | 3 |" in report
    assert report.index("assert_no_negative_amounts") < report.index("unique_fct_orders_order_id")
    assert not is_healthy(results)
