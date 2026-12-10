# Download the pinned Census finance release

Downloads the official archives listed in the source manifest and checks
their MD5 hashes before extraction. No upload or credentials are
involved. Census can revise a file at the same URL; a changed hash
requires review.

## Usage

``` r
download_cog(source_dir = "data/sources")
```

## Arguments

- source_dir:

  Local directory for official source archives.

## Value

The source archive manifest, invisibly.

## Examples

``` r
if (FALSE) download_cog() # \dontrun{}
```
