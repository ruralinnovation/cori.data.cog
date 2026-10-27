"""Summarize the pinned v3 audit and retain exact source-code operands."""
import csv
import collections
import hashlib
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
p = root / 'validation/final_reconciliation'
rules = list(csv.DictReader((root / 'data/cog/data_processed/vintage_census_2026_07_v3/harmonization_rules.csv').open()))
inputs = {c: {c.lstrip('_')} for r in rules for c in re.findall(
    r'(?<![A-Za-z_0-9])_?[A-Z0-9]{3}(?![A-Za-z_0-9])', r['formula'])}
for stage in ['modern', 'common']:
    for r in rules:
        if r['stage'] != stage:
            continue
        tokens = re.findall(r'[A-Za-z_][A-Za-z_0-9]*', r['formula'])
        unknown = [t for t in tokens if t != 'sum' and t not in inputs]
        assert not unknown, (r['variable'], unknown)
        inputs[r['variable']] = set().union(*(inputs.get(t, set()) for t in tokens if t != 'sum'))
operands = [{'variable': v, 'code': c} for v in inputs if len(v) > 3 for c in sorted(inputs[v])]
with (p / 'formula_source_operands.csv').open('w') as f:
    writer = csv.DictWriter(f, fieldnames=['variable', 'code'])
    writer.writeheader()
    writer.writerows(operands)

missing = list(csv.DictReader((p / 'missing_classified.csv').open()))
assert len(missing) == 77130
counts = collections.Counter(r['classification'] for r in missing)
by_year = collections.Counter((r['year'], r['classification']) for r in missing)
rows = [{'year': y, 'classification': c, 'cells': n} for (y, c), n in sorted(by_year.items())]
with (p / 'missing_summary.csv').open('w') as f:
    writer = csv.DictWriter(f, fieldnames=rows[0])
    writer.writeheader()
    writer.writerows(rows)

census = []
for f in sorted(p.glob('census_only_*.csv')):
    census.extend(csv.DictReader(f.open()))
with (p / 'census_only.csv').open('w') as f:
    writer = csv.DictWriter(f, fieldnames=census[0])
    writer.writeheader()
    writer.writerows(census)
benchmark = list(csv.DictReader((p / 'willamette_only.csv').open()))
assert len(census) == 816 and len(benchmark) == 437
key_summary = {}
for side, records, id_field, names_file, candidate_id in [
    ('census', census, 'source_id', 'census_name_candidates.csv', 'census_id'),
    ('willamette', benchmark, 'match_id', 'willamette_name_candidates.csv', 'willamette_id')]:
    candidates = list(csv.DictReader((p / names_file).open()))
    names = collections.Counter((r['year'], r[candidate_id]) for r in candidates)
    ledger = []
    for r in records:
        n = names[(r['year'], r[id_field])]
        conflict = False
        if side == 'willamette':
            for field, start, width in [('State_Code', 0, 2), ('Type_Code', 2, 1), ('County', 3, 3)]:
                value = r[field]
                if value not in ('', 'NA') and value.zfill(width) != r['match_id'][start:start+width]:
                    conflict = True
        ledger.append({'year': r['year'], 'source_id': r[id_field],
            'name': r.get('Name', r.get('government_name')),
            'same_name_scope_candidates': n, 'benchmark_identifier_component_conflict': conflict,
            'disposition': 'retain_source_identifier; do_not_force_match'})
    with (p / f'{side}_key_ledger.csv').open('w') as f:
        writer = csv.DictWriter(f, fieldnames=ledger[0])
        writer.writeheader()
        writer.writerows(ledger)
    key_summary[side] = {'unmatched': len(records), 'one_name_candidate': sum(v == 1 for v in names.values()),
                         'multiple_name_candidates': sum(v > 1 for v in names.values()),
                         'no_name_candidate': len(records) - len(names)}
summary = {'vintage': 'vintage_census_2026_07_v3', 'missing_nonzero': dict(counts), 'unmatched': key_summary}
(p / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
print(json.dumps(summary, indent=2))

manifest = {'review_date': '2026-10-26', 'census_vintage': summary['vintage'],
            'benchmark': json.loads((root / 'validation/willamette/manifest.json').read_text()),
            'evidence_md5': {f.name: hashlib.md5(f.read_bytes()).hexdigest()
                             for f in sorted(p.glob('*.csv'))}}
manifest['source_checksums_md5'] = hashlib.md5((root / 'data/cog/data_processed/vintage_census_2026_07_v3/source_checksums.csv').read_bytes()).hexdigest()
manifest['crosswalk_md5'] = hashlib.md5((root / 'data/sources/census-crosswalk/extracted/PID_GID_Crosswalk.txt').read_bytes()).hexdigest()
audit_sources = ['scripts/reconcile_missing_records.R', 'scripts/classify_missing_records.R',
                 'scripts/refine_missing_records.R', 'scripts/reconcile_unmatched_records.R',
                 'scripts/summarize_reconciliation.py', 'scripts/audit_missing_source_inputs.R',
                 'R/maintenance_cog.R', 'R/cog_internal.R']
manifest['scripts_md5'] = {name: hashlib.md5((root / name).read_bytes()).hexdigest()
                          for name in audit_sources}
(p / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
