# Source and methodology

## Scope and source records

The release includes Census government finance data for 1967 and
1970–2024, with 576 harmonized financial indicators. The historical
Individual Unit Finance archive supplies three wide tables per year
through 2011. Annual item files and government directories supply
2012–2024. The source manifest pins the exact archives and their
checksums.

Historical tables are joined on government ID after checking unique
keys, matching record sets and years. Annual records retain their Census
item codes, values, flags and source text. The native historical tables
remain available through
[`read_cog_source()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog_source.md).
Amounts are thousands of nominal dollars.

## Financial definitions

`inst/extdata/harmonization_rules.csv` contains the effective formulas.
The codebooks identify each variable’s financial family, units and
inputs. The formula audit and original source assignments preserve the
derivation of those definitions.

| Definition | Treatment |
|----|----|
| Income taxes | Annual T40 + T41: individual income and corporation net-income taxes. Historical published income totals are retained. |
| General expenditure | Exclude utility transfers and insurance benefits; include applicable education transfers. |
| Individual-government intergovernmental revenue | Include D11 interschool receipts. This differs from consolidation across governments. |
| Local education transfers | Modern M12 + Q12 corresponds to the broader historical M12 category; the school-to-school subset is restricted to school governments. |
| Environmental health | Include E27/F27/G27/M27 in the applicable health and expenditure totals. |
| Housing transfers to states | Include L50 in the applicable expenditure totals. |
| Repeated components | Count each source component once in a total. |

Definitions follow the [Census classification
manual](https://www2.census.gov/programs-surveys/govs/about/2006_classification_manual.pdf),
[2017 technical
documentation](https://www2.census.gov/programs-surveys/state/technical-documentation/complete-technical-documentation/statetechdoc2017.pdf)
and historical source guides. The codebook records historical limits,
including changes in school-transfer and miscellaneous-revenue
categories. An indicator name does not guarantee identical scope across
all years.

## Missing values

Source missingness is retained. Within a harmonized sum, missing
components are skipped unless every component is missing. A signed sum
can return a value when only one component is present; no missing
component is estimated.

An absent source item does not establish whether an activity is
inapplicable, unreported or unavailable in that year’s classification. A
structural zero can be appropriate when supporting information
establishes that a government has no relevant tax, service or financial
instrument. Users make that decision with the context required for their
analysis.

Across governments, any missing included value makes the sum missing.
Raw entity reads contain observed items only. Raw aggregates also
account for included governments without the selected item, so
incomplete reporting cannot appear to be a complete total. Aggregate
results include `n_records` and `n_reported`.

## Identifiers and geography

Historical GOVS codes are not FIPS codes. Historical county assignment
uses unambiguous identifier matches in Census’s 2013–2016 directories.
The earliest consistent directory year is recorded in
`geoid_reference_year`. This later location reference does not establish
historical boundaries or prove that a government occupied the same
county in every year.

Unmatched and conflicting records remain in entity data without a county
assignment. Modern records use the applicable Census identifier and
directory layout. Malformed directory identifiers are retained in source
records; unreliable parsed fields remain missing.

Source IDs and identifier namespaces are preserved. They should not be
treated as a single longitudinal government identifier without
additional linkage work.

## Aggregation and coverage

County and county/type results sum released local-government records
with an assigned county FIPS. They exclude state and federal governments
and unassigned local records from county totals while retaining those
entities in the data.
[`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md)
reports geographic assignment counts.

These are unweighted sums, not Census population estimates or
consolidated accounts. Transfers may appear in multiple governments’
finances, and a district’s service area may cross county boundaries.
Overlapping financial indicators must not be added together.

Annual sampling and reporting vary. The historical archive excludes
imputed records for 2002–2006. Changing coverage can affect a total
independently of changes in government activity. The package applies no
inflation adjustment, population normalization or rural classification.

## Reproducibility

Each immutable vintage records source URLs, checksums, codebooks,
formulas and coverage. Consumers can select the vintage explicitly and
inspect the [validation
summary](https://ruralinnovation.github.io/cori.data.cog/VALIDATION.md).
Maintainers can reproduce the source build and checks using
[MAINTAINING.md](https://ruralinnovation.github.io/cori.data.cog/MAINTAINING.md).
