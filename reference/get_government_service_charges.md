# Get Government Service Charges

Selects the service_charges family without renaming or rescaling source
variables.

## Usage

``` r
get_government_service_charges(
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

A tidy data frame; see
[`read_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog.md)
for columns and aggregation rules.

## See also

[`get_cog_codebook()`](https://ruralinnovation.github.io/cori.data.cog/reference/get_cog_codebook.md)

## Examples

``` r
if (FALSE) get_government_service_charges(years = 2022, geoids = "50027") # \dontrun{}
```
