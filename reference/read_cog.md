# Read Census finance indicators

Returns tidy data from a local vintage. Raw historical names and current
item codes are unchanged; harmonized names follow the full Willamette
dictionary. Both layers use thousands of nominal dollars.

## Usage

``` r
read_cog(
  layer = c("harmonized", "raw"),
  variables = NULL,
  years = NULL,
  geoids = NULL,
  government_types = NULL,
  aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog",
  vintage = "latest",
  max_rows = Inf
)
```

## Arguments

- layer:

  `"harmonized"` or `"raw"`.

- variables:

  Exact source or harmonized indicator names; `NULL` selects all.

- years:

  Integer years; `NULL` selects all available years.

- geoids:

  Five-character county FIPS codes.

- government_types:

  Census types: 0 state, 1 county, 2 municipality, 3 township, 4 special
  district, 5 school district, 6 federal.

- aggregation:

  `"entity"`, `"county"`, or `"government_type"`. The latter returns
  county totals separately for each government type.

- data_dir:

  Local COG data root.

- vintage:

  Release name or `"latest"`.

- max_rows:

  Optional maximum rows to collect in R. The default `Inf` returns the
  complete requested result without a row cap. A finite limit stops an
  oversized query without truncation. Large results must fit in memory;
  use narrower queries or export batches when needed.

## Value

A data frame with `year`, `variable`, `value`, and government or county
identifiers. Entity rows include source identifiers and provenance.
Aggregated rows include `n_records` and `n_reported`; any missing
included value makes the sum missing. For raw item years, an absent item
also counts as missing for an included government. Entity reads retain
only observed items.

## Details

County sums include types 1 through 5 with assigned county FIPS. These
are sums of records, not Census weighted population estimates or
consolidated county accounts. Intergovernmental transfers can be counted
more than once. A government's location does not define its service
area.

## See also

[`get_cog_codebook()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_codebook.md),
[`get_cog_coverage()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_coverage.md),
[`read_cog_source()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog_source.md)

## Examples

``` r
if (FALSE) { # \dontrun{
read_cog(variables = "Total_Revenue", years = 2022, geoids = "50027")
read_cog(layer = "raw", variables = "T01", years = 2022)
} # }
```
