# Download a prepared Census finance release from S3

Downloads a complete release into the same local layout used by
[`read_cog()`](https://ruralinnovation.github.io/cori.data.cog/reference/read_cog.md).
Every file is checked against the release manifest before the local
latest pointer changes. Public access uses HTTPS and needs no AWS
credentials. Authenticated access uses credentials available to the AWS
CLI in this R process.

## Usage

``` r
download_cog_snapshot(
  data_dir = "data/cog",
  vintage = "latest",
  s3_bucket = "cori.data.cog",
  region = "us-east-1",
  anonymous = TRUE,
  quiet = FALSE,
  max_attempts = 3L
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

- anonymous:

  Use public HTTPS access. Set `FALSE` for authenticated AWS CLI access.

- quiet:

  Suppress download progress and retry messages.

- max_attempts:

  Maximum transfer attempts per file, including the first attempt.

## Value

The completed local vintage directory, invisibly.

## Details

Progress reports completed files and verified bytes. Interrupted
downloads retain verified files in a `.downloading` directory beside the
final release. Run the same command again to resume. Incomplete or
damaged files are downloaded again in full; recovery does not resume
partway through a file. A changed source or manifest cannot be mixed
with a partial release. Only one download can write to a data directory
at a time. Use a local disk with file-lock support. The transfer timeout
is at least 300 seconds, and the previous R timeout option is restored
on exit.

## Examples

``` r
if (FALSE) { # \dontrun{
download_cog_snapshot(data_dir = "data/cog")
get_government_taxes(variables = "Property_Tax", years = 2024)
} # }
```
