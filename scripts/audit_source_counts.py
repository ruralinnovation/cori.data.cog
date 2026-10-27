"""Count every published source row independently of the R/DuckDB build."""
import csv
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sources = root / "data/sources"
files = list(csv.DictReader((root / "inst/extdata/source_files.csv").open()))
rows = []
for item in files:
    for field in ("finance_a", "finance_b", "finance_c", "directory"):
        if not item[field]:
            continue
        path = sources / item[field]
        with path.open("rb") as stream:
            count = sum(1 for _ in stream)
        if item["layout"] == "historical":
            count -= 1
        rows.append(dict(year=item["year"], layout=item["layout"], part=field,
                         path=item[field], source_rows=count))
output = root / "validation/source_record_counts.csv"
with output.open("w") as stream:
    writer = csv.DictWriter(stream, fieldnames=rows[0])
    writer.writeheader()
    writer.writerows(rows)
print(f"Counted {len(rows)} files independently of the production parser.")
