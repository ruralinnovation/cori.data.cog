# Build a local Census finance vintage

Processes every source year and all 576 harmonized financial indicators.
Raw Census fields and item flags are retained. Willamette data is not a
production input. A failed build never changes the latest-vintage
pointer.

## Usage

``` r
build_cog_local(
  source_dir = "data/sources",
  data_dir = "data/cog",
  vintage = "census_2026_07",
  years = NULL,
  resume = FALSE
)
```

## Arguments

- source_dir:

  Directory populated by
  [`download_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/download_cog.md).

- data_dir:

  Local COG data root.

- vintage:

  New release name. Existing releases are never overwritten.

- years:

  Years to build; `NULL` builds the entire pinned release.

- resume:

  Resume an incomplete build with unchanged source files and rules. Do
  not resume after changing financial processing code.

## Value

The completed vintage directory, invisibly.

## Examples

``` r
if (FALSE) build_cog_local(vintage = "census_2026_07") # \dontrun{}
```
