# Compare every harmonized indicator with a Willamette release

Compares all overlapping years and all 576 indicators on unambiguous
government identifiers. Reports unmatched and ambiguous keys separately.
Differences are reported without changing either source.

## Usage

``` r
compare_cog_willamette(
  willamette_csv,
  output_dir = "validation/willamette",
  data_dir = "data/cog",
  vintage = "latest"
)
```

## Arguments

- willamette_csv:

  Path to the complete published Willamette CSV.

- output_dir:

  New or existing local comparison directory.

- data_dir:

  Local COG data root.

- vintage:

  Release name or `"latest"`.

## Value

Paths to comparison results, invisibly.
