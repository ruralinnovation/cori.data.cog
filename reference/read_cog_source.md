# Read a native Census source table

Returns all original fields as stored, including historical flags and
weights or current item records with the original fixed-width source
text. Historical financial values remain character strings in this
native view.

## Usage

``` r
read_cog_source(
  year,
  part = c("a", "b", "c"),
  data_dir = "data/cog",
  vintage = "latest",
  max_rows = Inf
)
```

## Arguments

- year:

  One source year.

- part:

  Historical file `"a"`, `"b"`, or `"c"`; ignored for item files.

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

A data frame containing the native Census fields.
