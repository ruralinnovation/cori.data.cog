# cori.data.cog

An R package for accessing US Census Bureau government finance data.
Read raw Census records or 576 harmonized financial indicators covering
revenue, expenditures, taxes, service charges, debt and assets. The
current release includes 1967 and 1970–2024.

## Installation

``` r

# install.packages("remotes")
remotes::install_github("ruralinnovation/cori.data.cog")
```

## Quick start

``` r

library(cori.data.cog)

# Download the complete release once, then query it as needed
download_cog_snapshot(data_dir = "data/cog")

# Find indicators and their Census definitions
get_cog_codebook()

# Revenue for individual governments in selected counties
get_government_revenue(
  variables = "Total_Revenue", years = 2024,
  geoids = c("33009", "33011")
)

# Original Census property-tax records
get_government_taxes(
  layer = "raw", variables = "T01", years = 2024,
  geoids = c("33009", "33011")
)

# Expenditure totals separated by government type within each county
get_government_expenditures(
  variables = "Total_Expenditure", years = 2024,
  geoids = c("33009", "33011"), aggregation = "government_type"
)
```

The complete download is about 1.55 GB and requires no AWS credentials.
Files are checked against the release manifest before they become
available for queries. `data_dir` names the folder where the downloaded
data are stored; use the same folder in subsequent calls if you change
the default.

------------------------------------------------------------------------

## Functions

| Function | Returns |
|----|----|
| [`get_government_revenue()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_revenue.md) | Revenue, including taxes and service charges |
| [`get_government_expenditures()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_expenditures.md) | Expenditures by function and type |
| [`get_government_taxes()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_taxes.md) | Tax revenues |
| [`get_government_service_charges()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_service_charges.md) | Charges for government services |
| [`get_government_debt()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_debt.md) | Debt indicators |
| [`get_government_assets()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_assets.md) | Cash and security holdings |
| [`read_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog.md) | Indicators across financial families |
| [`get_cog_codebook()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_codebook.md) | Variable definitions, methodology and available functions |
| [`get_attribution()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_attribution.md) | Census source and CORI Rural Dataverse attribution and links |
| [`get_cog_directory()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_directory.md) | Government identifiers and geographic information |
| [`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md) | Annual record counts and county assignment coverage |

Financial readers share `layer`, `variables`, `years`, `geoids`,
`government_types`, `aggregation`, `data_dir` and `vintage` parameters.
Results use tidy, long format, with `year`, `variable` and `value`
alongside government or county identifiers. Aggregate results also
include `n_records` and `n_reported`.

Explore the package reference without downloading data:

``` r

get_cog_codebook(section = "methodology")
get_cog_codebook(section = "functions")
book <- get_cog_codebook(family = "taxes", section = "all")
book$variables
get_attribution()
```

The default codebook call still returns the variable table. The `"all"`
option adds methodology and the complete public function reference in a
named list.
[`get_attribution()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_attribution.md)
describes the Census source and the package’s place in CORI’s [Rural
Dataverse](https://dataverse.ruralinnovation.us/).

------------------------------------------------------------------------

## Raw and harmonized data

| `layer` | Contents | Property-tax example |
|----|----|----|
| `"raw"` | Released Census financial fields and item codes | `"Property Tax"` through 2011; `"T01"` from 2012 |
| `"harmonized"` | Named indicators calculated from Census fields using documented definitions | `"Property_Tax"` |

The default is `layer = "harmonized"`. Both layers retain source units:
**thousands of nominal dollars**. A value of 120 represents \$120,000.
Inflation adjustments and per-capita measures are left to the user.

``` r

# Historical source fields
get_government_taxes(
  layer = "raw", variables = "Property Tax", years = 2000,
  geoids = "50027"
)

# Harmonized indicators across years
get_government_taxes(
  variables = "Property_Tax", years = c(2000, 2024),
  geoids = "50027"
)
```

[`read_cog_source()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog_source.md)
provides the native source tables, including identifiers, flags and
other fields. The codebook records definitions and historical
comparability notes. Not every indicator is available in every year.

------------------------------------------------------------------------

## Governments and geography

| `aggregation`       | One row for each                            |
|---------------------|---------------------------------------------|
| `"entity"`          | Government, year and indicator              |
| `"government_type"` | County, government type, year and indicator |
| `"county"`          | County, year and indicator                  |

The default is `aggregation = "entity"`. Use five-character county FIPS
codes in `geoids` and Census government-type codes in
`government_types`.

| Code | Government type                      |
|------|--------------------------------------|
| `0`  | State                                |
| `1`  | County                               |
| `2`  | Municipality                         |
| `3`  | Township                             |
| `4`  | Special district                     |
| `5`  | School district                      |
| `6`  | Federal, where present in the source |

``` r

# County governments only
get_government_revenue(
  variables = "Total_Revenue", years = 2024,
  government_types = "1", geoids = c("33009", "33011")
)

# All included local governments aggregated within each county
get_government_revenue(
  variables = "Total_Revenue", years = 2024,
  aggregation = "county", geoids = c("33009", "33011")
)
```

County aggregates include types 1–5 with an assigned county FIPS code.
They sum released records without survey weights. Transfers between
governments can appear more than once, and a district’s county of
location may differ from its service area. These are not consolidated
county accounts.

Historical county assignments use later Census directories. Unmatched or
ambiguous governments remain in entity data without a county assignment.
Check `geoid_reference_year` and
[`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md)
when studying change over time.

------------------------------------------------------------------------

## What this means for rural research

Government finance data help describe the resources available for public
services and investment in rural communities: where revenue comes from,
which governments provide services, and how spending is distributed
across education, health, infrastructure and other functions.

Keeping government types separate matters. A county government’s budget
captures a different set of activities from the combined finances of its
municipalities, townships, school districts and special districts. Use
entity or government-type results to examine those differences before
combining records.

The package includes rural and urban places. Join county FIPS codes to
the rural classification appropriate for your question, and state which
classification and year you use. County totals describe assigned
government records; they do not isolate spending on rural residents
within a county.

------------------------------------------------------------------------

## Coverage and missing values

The release contains 56 finance years: 1967 and 1970–2024. It covers the
finance program, not the separate government employment and organization
surveys. Annual samples and reporting coverage vary; the historical
archive omits imputed records for 2002–2006.

Missing source values remain missing. An absent item may reflect an
inapplicable tax or service, but the record alone does not establish a
zero. Within a harmonized sum, missing components are skipped unless all
are missing. Across governments, a missing included value makes the
aggregate missing. `n_records` and `n_reported` show the number included
and reporting.

All readers return the complete requested result by default
(`max_rows = Inf`). There is no row cap or silent truncation. If you set
a finite `max_rows`, an oversized request stops with its row count
instead of returning partial data.

Large government-level extracts can require substantial memory. Request
`aggregation = "county"` directly when county totals are needed;
aggregation happens before data enter R. For complete entity extracts
that do not fit in memory, save smaller year/indicator batches. See the
[county aggregation and large-query
walkthrough](https://ruralinnovation.github.io/cori.data.cog/vignettes/getting-started.Rmd)
for examples covering all six financial readers.

------------------------------------------------------------------------

## Vintages

Each release has a versioned snapshot, such as `"census_2026_07_v3"`.
Download the latest release or select a specific vintage for
reproducibility.

``` r

latest_cog_vintage()

# Download a specific release
download_cog_snapshot(vintage = "census_2026_07_v3")
```

Readers use the downloaded snapshot. Run
[`download_cog_snapshot()`](https://ruralinnovation.github.io/cori.data.cog/reference/download_cog_snapshot.md)
again to check for a newer release; a reader call does not automatically
refresh it.

Downloads report completed files and verified megabytes. If a download
stops, run the same command again: verified files are reused, and
incomplete files are downloaded again. Each transfer gets up to three
attempts. Use `quiet = TRUE` to hide progress or `max_attempts` to
change the retry count. The local release becomes available only after
all files pass validation. Use an explicit vintage to resume that same
release if a newer one appears.

------------------------------------------------------------------------

## Source and methodology

Data come from the [US Census Bureau government finance
program](https://www.census.gov/programs-surveys/gov-finances.html). The
package retains raw records and calculates harmonized indicators using
explicit formulas. Each release records its source files, checksums,
definitions and coverage. Financial concepts and item codes are
described in the [Census Government Finance and Employment
Classification Manual
(2006)](https://www2.census.gov/programs-surveys/govs/about/2006_classification_manual.pdf).

We thank Willamette University for their thoughtful harmonization of the
Census of Governments data files. Their work informed our approach to
harmonizing indicators across years using consistent definitions, while
accounting for changes in Census reporting.

See
[Methodology](https://ruralinnovation.github.io/cori.data.cog/METHODOLOGY.md)
for source definitions, geography and aggregation rules, and
[Validation](https://ruralinnovation.github.io/cori.data.cog/VALIDATION.md)
for release checks.

------------------------------------------------------------------------

## Citation

Elliott, L. D. (2026). *cori.data.cog: Raw and harmonized Census
government finance data* (Version 0.2.1) \[R package\].
<https://github.com/ruralinnovation/cori.data.cog>

``` r

citation("cori.data.cog")
```

------------------------------------------------------------------------

## About the author

Lindsey Dale Elliott is a Data Scientist at the Center on Rural
Innovation. His research focuses on economic opportunity in rural
communities, examining how local institutions, investment, and workforce
opportunities shape their development. His work spans entrepreneurship
and business formation, the role of colleges and universities in
regional economies, the economic effects of broadband investment, and
access to public and philanthropic funding. He also studies pathways
into technology careers for workers without four-year degrees and how
communities respond to major employment losses and changes in their
industrial base.

His work combines statistical analysis, geographic data, and
reproducible research tools to connect national economic patterns with
local experience. He develops datasets, software, and visualizations
that help researchers and community leaders understand rural economies,
assess investments, and make informed decisions about their communities’
futures.
