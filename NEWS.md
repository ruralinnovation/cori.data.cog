# Development version

* Add methodology, a complete function reference and a combined view to
  `get_cog_codebook()`, preserving its default variable-table output.
* Add `get_attribution()` with Census source and CORI Rural Dataverse
  descriptions and links.
* Add a pkgdown reference site configuration and build workflow.

# cori.data.cog 0.2.1

* Report download progress, retry failed transfers and resume interrupted
  downloads using files that match the release checksums.
* Add package checks on Linux, macOS and Windows, including runnable vignettes.
* Remove the default row cap from financial readers, native source reads and
  directory reads. Keep finite row limits as an explicit user option.
* Expand county aggregation examples across all financial families and
  document complete extracts, optional limits and batch exports.

# cori.data.cog 0.2.0

* Read raw Census government finance records and 576 harmonized indicators
  covering revenue, expenditure, taxes, service charges, debt and assets.
* Retain native fields, source flags, identifiers and provenance.
* Provide individual-government, county and county-by-government-type views
  with geographic assignment information and reporting counts.
* Preserve missing values, including absent raw items in county aggregation.
* Download versioned raw and harmonized releases from S3 over public HTTPS,
  with file checksums and snapshot validation.
* Document financial definitions, historical category limits, geography and
  coverage. Include source audits and runnable synthetic vignette examples.
* Add a package citation and guidance for rural research.
