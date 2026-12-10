# Publish a validated Census finance release to S3

Uploads native and raw records under `data_raw/`, and harmonized records
and metadata under `data_processed/`. It refuses to overwrite an
existing vintage. A fresh authenticated download verifies the uploaded
files before `_LATEST` is updated. No bucket policy or public-access
setting is changed.

## Usage

``` r
write_cog_to_s3(
  data_dir = "data/cog",
  vintage = "latest",
  s3_bucket = "cori.data.cog",
  region = "us-east-1"
)
```

## Arguments

- data_dir:

  Local COG data root.

- vintage:

  Release name or `"latest"`.

- s3_bucket:

  Bucket containing `data_raw/` and `data_processed/`.

- region:

  AWS region.

## Value

A release manifest, invisibly.

## Examples

``` r
if (FALSE) write_cog_to_s3(vintage = "census_2026_07_v3") # \dontrun{}
```
