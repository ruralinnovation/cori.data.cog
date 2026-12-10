# Release validation

The current release is `census_2026_07_v3`. It covers 56 finance years,
1967 and 1970–2024, with 2,124,512 government-year records and 576
harmonized financial indicators. The 12,497,328 raw records mix
historical government rows with annual item rows; those two record
counts measure different units.

## Source and structure checks

- All 336 snapshot checks pass, covering schema, unique entity keys,
  record counts, retained raw entities and documented item codes.
- All 173 independent Census audit checks pass, covering source
  retention, direct historical mappings and income, transfer, health and
  expenditure definitions.
- The separate source-count audit covers 155 finance and directory
  files.
- The package test suite passed 151 assertions, and `R CMD check`
  returned `Status: OK`. Vignette reader examples execute on clearly
  labeled synthetic records.

Compact evidence is retained under
[validation/](https://ruralinnovation.github.io/cori.data.cog/validation/).
The [source
methodology](https://ruralinnovation.github.io/cori.data.cog/METHODOLOGY.md)
describes coverage, missing values, financial definitions and historical
geographic limits. These checks support the documented implementation;
they do not establish suitability for every analysis or remove source
limitations.

## Distribution and consumer checks

The S3 release has 323 files totaling 1,554,131,400 bytes. Fresh
authenticated and anonymous downloads matched every release checksum and
file size and passed all 336 snapshot checks.

On 2026-10-27, version 0.2.1 installed from GitHub into a temporary R
library using authorized access to the private repository. Existing
dependencies were reused. GitHub and AWS credentials were then disabled
for a fresh S3 download. Raw and harmonized property-tax reads passed
for 2000 and 2024, including agreement in reported values and county
aggregation coverage.

GitHub installation requires repository access while the repository is
private. S3 data downloads use public HTTPS and require no AWS
credentials. The public-read policy allows object downloads under the
two release prefixes; anonymous bucket listing remains unavailable.

## Complete-result reader check

The default row cap was removed from all financial, source and directory
readers. An unrestricted 2022 tax query returned all 2,753,389 rows,
covering 31 indicators and 88,819 governments. An explicitly supplied
one-million-row limit still stopped that query without returning a
partial result.

All six 2024 county-level financial readers returned the expected row
and indicator counts. The expanded county aggregation and batch-export
vignette executed successfully; the package check returned `Status: OK`.

## Download recovery checks

The download tests simulate interrupted transfers, damaged local files,
invalid remote checksums and changed release manifests. They verify that
recovery reuses valid files, replaces incomplete files and keeps the
previous release active until the new snapshot passes validation. GitHub
checks build the package and vignettes and run the tests on Linux, macOS
and Windows.
