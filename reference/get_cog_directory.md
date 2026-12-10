# Read the government directory

Read the government directory

## Usage

``` r
get_cog_directory(
  years = NULL,
  data_dir = "data/cog",
  vintage = "latest",
  max_rows = Inf
)
```

## Arguments

- years:

  Integer years; `NULL` selects all available years.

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

Directory records, including original directory lines for item years.
