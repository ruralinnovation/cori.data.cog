# Audit a local build against its Census inputs

Checks annual source lines, independent tax and transfer identities, and
historical published fields. This audit does not use Willamette values.

## Usage

``` r
audit_cog_census(
  source_dir = "data/sources",
  data_dir = "data/cog",
  vintage = "latest"
)
```

## Arguments

- source_dir:

  Directory populated by
  [`download_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/download_cog.md).

- data_dir:

  Local COG data root.

- vintage:

  Completed vintage name, or `"latest"`.

## Value

A data frame of checks and failure counts.
