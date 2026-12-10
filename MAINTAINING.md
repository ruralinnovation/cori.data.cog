# Maintaining cori.data.cog

## Source releases

Review official Census releases, file layouts, finance years and
directory years before updating `inst/extdata/source_archives.csv` and
`source_files.csv`. Census can revise an archive without changing its
URL. Investigate a checksum change before updating the pinned manifest.

Keep the original downloaded files. Check unique government IDs and
matching keys across historical parts, and retain annual source flags
and identifiers. Document any necessary source repair in
`source_repairs.csv`; never silently skip malformed records or overwrite
the original archive.

## Build and validate

``` r

pkgload::load_all()
download_cog()
build_cog_local(vintage = "your_new_vintage")
get_cog_coverage()
validate_cog_snapshot()
audit_cog_census()
```

Choose a new vintage after changing source files or financial rules. An
incomplete build stays in a `.building` directory. A resumed build
verifies source hashes and rules before reusing completed years. The
latest pointer changes only after a complete snapshot passes validation.

The codebooks and effective formulas belong in the package. Preserve
source attribution, explain changes in financial scope, and update the
methodology and tests when behavior changes. Do not infer zeros from
absent items or substitute new detail for a broader historical category.

The source-count script is `scripts/audit_source_counts.py`; the Census
audit entry point is `scripts/audit_census.R`. Full builds require
several gigabytes of storage for archives, extracted sources, temporary
work and snapshots.

## Package checks

``` r

roxygen2::roxygenise()
testthat::test_local()
```

Run `R CMD build` and `R CMD check` on the resulting source archive.
Keep test fixtures small and synthetic. Execute the vignette examples,
check consumer installation, and verify both source formats after
changes to readers.

## S3 releases

[`write_cog_to_s3()`](https://ruralinnovation.github.io/cori.data.cog/reference/write_cog_to_s3.md)
publishes a validated vintage under `data_raw/` and `data_processed/` in
`cori.data.cog`. It refuses to overwrite an existing vintage, verifies a
fresh download, and then updates `_LATEST`. Publishing requires
authorized AWS access and an explicit release decision.

[`download_cog_snapshot()`](https://ruralinnovation.github.io/cori.data.cog/reference/download_cog_snapshot.md)
verifies each downloaded file before updating the consumer’s cache.
Public HTTPS access requires no AWS CLI or credentials. Authenticated
downloads and publishing use the AWS CLI with credentials supplied by
the environment. Never store credentials in package files.

The publishing function does not change bucket policies. Verify public
access separately after any access-policy change.
