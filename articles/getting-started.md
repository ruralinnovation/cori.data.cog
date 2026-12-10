# Working with Census government finance data

`cori.data.cog` reads government finance data from the US Census Bureau.
Choose raw source fields or 576 harmonized financial indicators. Amounts
are **thousands of nominal dollars**: a value of 120 means \$120,000.

The examples run on three **fictional governments** in a temporary
vintage: a county government, a municipality and a special district.
Replace `data_dir = demo_dir` with your downloaded data folder for
Census observations. The complete release covers 1967 and 1970–2024.

## Download the complete release

``` r

download_cog_snapshot(data_dir = "data/cog")
```

This downloads both raw and harmonized data from S3 without AWS
credentials. It verifies each file against the release manifest. The
download has no row limit. The package reads your downloaded files when
you request indicators. This network step is not executed when building
the vignette.

## Choose indicators

All six financial readers support the same filters and aggregation
choices. Omitting `variables` returns every indicator in the selected
financial family. Omitting `years` selects every available year.

| Function | Financial family |
|----|----|
| [`get_government_revenue()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_revenue.md) | Revenue, including taxes and service charges |
| [`get_government_expenditures()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_expenditures.md) | Expenditure |
| [`get_government_taxes()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_taxes.md) | Taxes |
| [`get_government_service_charges()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_service_charges.md) | Service charges |
| [`get_government_debt()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_debt.md) | Debt |
| [`get_government_assets()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_government_assets.md) | Cash and security holdings |

``` r

book <- get_cog_codebook(family = "taxes")
book[book$variable %in% c("Property_Tax", "Total_Income_Taxes"),
     c("variable", "description", "census_codes_or_formula")]
#>              variable        description census_codes_or_formula
#> 2        Property_Tax       Property Tax                     T01
#> 25 Total_Income_Taxes Total Income Taxes           sum(T40, T41)
```

Results are long: each indicator appears in its own row with a
`variable` name and a `value`. Revenue contains taxes and service
charges, and financial totals can overlap their components. Do not add
all indicators together or sum results across overlapping families.

## Read the methodology and function reference

The codebook also provides a short methodology and a reference for every
public function. These describe the installed package and need no
download. The default call continues to return the indicator table used
above.

``` r

methodology <- get_cog_codebook(section = "methodology")
knitr::kable(methodology[methodology$topic %in% c("Harmonization", "Missing values"), ])
```

|  | topic | description |
|:---|:---|:---|
| 2 | Harmonization | Indicators use consistent definitions and documented historical mappings, with adjustments for changes in Census reporting. Formulas follow Census classification manuals and source guides. Read each indicator’s formula and definition notes: a shared name does not guarantee identical scope across years. |
| 4 | Missing values | Source missingness is retained. Within a harmonized sum, missing components are skipped unless all components are missing. Across governments, any missing included value makes the total missing. An absent item alone does not establish a structural zero. |

``` r

functions <- get_cog_codebook(section = "functions")
knitr::kable(functions[functions$category == "Readers", ])
```

|  | function | category | description |
|:---|:---|:---|:---|
| 5 | get_cog_directory | Readers | Read government identifiers, names and geographic information. |
| 6 | get_government_assets | Readers | Read cash and security holdings by government, county or county and government type. |
| 7 | get_government_debt | Readers | Read debt indicators by government, county or county and government type. |
| 8 | get_government_expenditures | Readers | Read expenditures by government, county or county and government type. |
| 9 | get_government_revenue | Readers | Read revenue, including taxes and service charges, by government, county or county and government type. |
| 10 | get_government_service_charges | Readers | Read service charges by government, county or county and government type. |
| 11 | get_government_taxes | Readers | Read taxes by government, county or county and government type. |
| 12 | read_cog | Readers | Read raw or harmonized indicators across financial families with shared filters and aggregation choices. |
| 13 | read_cog_source | Readers | Read native Census source tables and retained source fields for one year. |

Use `section = "all"` to keep the selected indicators, methodology and
function reference together. Family and vintage filters apply to the
indicator table.

``` r

reference <- get_cog_codebook(family = "taxes", section = "all")
names(reference)
#> [1] "variables"   "methodology" "functions"
```

For source and project attribution, including the Rural Dataverse link:

``` r

attribution <- get_attribution()
cat(attribution$source, attribution$scope, attribution$project, sep = "\n\n")
#> The US Census Bureau's Census of Governments describes the organization, employment and finances of state and local governments. It is conducted every five years, in years ending in 2 and 7.
#> 
#> cori.data.cog provides raw records and harmonized indicators from the Census of Governments finance files and related annual government finance data. It covers revenues, expenditures, taxes, service charges, debt and assets; the separate employment and organization datasets are not included.
#> 
#> cori.data.cog is part of the Center on Rural Innovation's Rural Dataverse, a collection of data, tools, research and analysis for understanding rural communities.
attribution$links["rural_dataverse"]
#>                         rural_dataverse 
#> "https://dataverse.ruralinnovation.us/"
```

Use `citation("cori.data.cog")` for the package’s bibliographic
citation.

## Read individual governments

``` r

taxes <- get_government_taxes(
  variables = "Property_Tax",
  years = 2024,
  data_dir = demo_dir
)
taxes[, c("government_name", "government_type", "variable", "value")]
#>    government_name government_type     variable value
#> 1   Example County               1 Property_Tax   120
#> 2     Example Town               2 Property_Tax    80
#> 3 Example District               4 Property_Tax    NA
```

The default `aggregation = "entity"` keeps governments separate. Raw
records use Census item codes from 2012 onward and historical field
names through 2011. Property tax is `T01` in the modern files and
`Property Tax` in the historical tables.

``` r

raw_taxes <- get_government_taxes(
  layer = "raw",
  variables = "T01",
  years = 2024,
  data_dir = demo_dir
)
raw_taxes[, c("government_name", "variable", "value", "flag")]
#>   government_name variable value flag
#> 1  Example County      T01   120    R
#> 2    Example Town      T01    80    R
```

Only two example governments have a T01 item. The raw entity result
contains those two records; the harmonized result retains the district
with a missing value. An absent item does not establish a zero.

## Aggregate every financial family to counties

Set `aggregation = "county"` in any financial reader. These calls return
all indicators in each family, with one row per county, year and
indicator.

``` r

county_revenue <- get_government_revenue(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
county_expenditures <- get_government_expenditures(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
county_taxes <- get_government_taxes(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
county_service_charges <- get_government_service_charges(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
county_debt <- get_government_debt(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
county_assets <- get_government_assets(
  years = 2024, aggregation = "county", data_dir = demo_dir
)
```

Filter the same way in each call. For example, select two tax indicators
and one county using its five-character FIPS code:

``` r

county <- get_government_taxes(
  variables = c("Property_Tax", "Total_Income_Taxes"),
  years = 2024,
  geoids = "50027",
  aggregation = "county",
  data_dir = demo_dir
)
county[, c("geoid", "year", "variable", "value", "n_records", "n_reported")]
#>   geoid year           variable value n_records n_reported
#> 1 50027 2024       Property_Tax    NA         3          2
#> 2 50027 2024 Total_Income_Taxes    NA         3          1
```

The example property-tax total is missing: three governments are
included, but only two report the item. `n_records` counts included
governments and `n_reported` counts nonmissing values. Inspect these
before interpreting totals. The same rule applies to revenue,
expenditures, service charges, debt and assets.

``` r

county$complete_reporting <- county$n_reported == county$n_records
county[, c("geoid", "variable", "complete_reporting")]
#>   geoid           variable complete_reporting
#> 1 50027       Property_Tax              FALSE
#> 2 50027 Total_Income_Taxes              FALSE
```

A county total includes county, municipal, township, special-district
and school-district governments with an assigned county FIPS. State and
federal records remain available as entities but are excluded from
county aggregates. These are unweighted sums of released records, not
Census population estimates or consolidated accounts. Transfers can
appear in several governments’ finances, and a district may serve more
than its county of location.

### Separate government types

Use `aggregation = "government_type"` to retain a separate county total
for each type. The example below uses taxes; the same argument works in
all six financial readers.

``` r

by_type <- get_government_taxes(
  variables = "Property_Tax",
  years = 2024,
  aggregation = "government_type",
  data_dir = demo_dir
)
by_type[, c("geoid", "government_type", "value", "n_records", "n_reported")]
#>   geoid government_type value n_records n_reported
#> 1 50027               1   120         1          1
#> 2 50027               2    80         1          1
#> 3 50027               4    NA         1          0
```

**County governments** and **all governments located in a county** are
different populations. To select only the county government, use
`government_types = "1"`. This intentionally changes the scope; it does
not fill missing reports from other government types.

``` r

county_government <- get_government_taxes(
  variables = "Property_Tax",
  years = 2024,
  government_types = "1",
  aggregation = "county",
  data_dir = demo_dir
)
county_government[, c("geoid", "value", "n_records", "n_reported")]
#>   geoid value n_records n_reported
#> 1 50027   120         1          1
```

### Aggregate raw indicators

County and government-type aggregation also work with `layer = "raw"`.
An absent item counts as missing for an included government in raw
aggregates. Raw entity reads continue to contain only observed items.

``` r

raw_county <- get_government_taxes(
  layer = "raw", variables = "T01", years = 2024,
  aggregation = "county", data_dir = demo_dir
)
raw_county[, c("geoid", "variable", "value", "n_records", "n_reported")]
#>   geoid variable value n_records n_reported
#> 1 50027      T01    NA         3          2
```

Historical county assignments use later Census directories; inspect
`geoid_reference_year` and
[`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md)
for geographic limits. Financial definitions also change across source
periods. Read the codebook’s `definition_notes` before interpreting long
time series.

## Request complete results

There is **no default row cap**. All financial readers,
[`read_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog.md),
[`read_cog_source()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog_source.md)
and
[`get_cog_directory()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_directory.md)
use `max_rows = Inf` and return the complete requested result. They do
not sample or truncate it.

Long-format government data can be large. For the `census_2026_07_v3`
release, all 2024 harmonized indicators in each family produce these row
counts:

| Family          | Indicators | Government rows | County rows |
|-----------------|-----------:|----------------:|------------:|
| Revenue         |        126 |       3,089,520 |     387,450 |
| Expenditure     |        296 |       7,257,920 |     910,200 |
| Taxes           |         31 |         760,120 |      95,325 |
| Service charges |         21 |         514,920 |      64,575 |
| Debt            |        134 |       3,285,680 |     412,050 |
| Assets          |         20 |         490,400 |      61,500 |

These counts include missing values. A census year can have more
governments than an annual sample year, and multiple years increase the
result further. The downloaded Parquet files are compressed; the
resulting R data frame can require substantially more memory.

County aggregation runs in DuckDB before the result enters R. If county
totals are your goal, request them directly instead of loading all
governments and then summing in R. If you need individual governments,
keep entity aggregation and retrieve them in manageable groups when
necessary.

You may set an optional limit yourself. When exceeded, the function
stops with the requested row count; it does not return a partial result.

``` r

bounded <- get_government_taxes(
  years = 2024,
  aggregation = "county",
  data_dir = demo_dir,
  max_rows = 1000
)
nrow(bounded)
#> [1] 31
```

### Save large extracts in smaller pieces

Every requested row is still available when you split a query. This
example saves two expenditure indicators one indicator and year at a
time. Replace the reader and codebook family to use revenue, taxes,
service charges, debt or assets. For county totals, change `aggregation`
to `"county"`.

``` r

selected_years <- 2024
selected_variables <- c("Total_Expenditure", "Direct_General_Expend")
output_dir <- tempfile("cog-expenditure-extract-")
dir.create(output_dir)

for (year in selected_years) {
  for (variable in selected_variables) {
    piece <- get_government_expenditures(
      years = year,
      variables = variable,
      aggregation = "entity",
      data_dir = demo_dir
    )
    utils::write.csv(
      piece,
      file.path(output_dir, paste0(year, "_", variable, ".csv")),
      row.names = FALSE
    )
    rm(piece)
  }
}
length(list.files(output_dir))
#> [1] 2
```

To export the entire expenditure family, set `selected_variables` to
`get_cog_codebook(family = "expenditure")$variable` and choose the
required years. Use a persistent output folder for your own extracts.
Saving each piece before reading the next avoids holding the entire
extract in R at once. Combining all pieces into one data frame later
requires enough memory for the complete result. Removing the package’s
row cap does not remove your computer’s memory limits.

## Source and methodology

The [Census Government Finance and Employment Classification Manual
(2006)](https://www2.census.gov/programs-surveys/govs/about/2006_classification_manual.pdf)
explains the financial concepts, item codes and government
classifications. The package’s source manifests and codebooks record the
definitions used for each release, including later classification
changes.

Missing source items remain missing. Within a harmonized sum, missing
components are skipped unless all are missing; across governments,
missing included values propagate to the total. A structural zero may be
appropriate when supporting information establishes that no relevant
tax, service or instrument exists. The package leaves that decision to
the researcher and adds no population normalization, inflation
adjustment or research categories.
