# Versioned Census releases in S3
# Raw records and harmonized data share one immutable release manifest.

#' Run the AWS CLI with the current process credentials
#' @keywords internal
.cog_aws <- function(args) {
  if (!nzchar(Sys.which("aws")))
    stop("The AWS CLI is required for authenticated S3 access.")
  result <- system2("aws", vapply(c(args, "--no-cli-pager"), shQuote, character(1)), stdout = TRUE,
    stderr = TRUE)
  status <- attr(result, "status")
  if (!is.null(status) && status != 0) {
    stop("AWS command failed: ", paste(utils::head(args, 2), collapse = " "), ". Check credentials, bucket permissions and network access. No release pointer was changed.")
  }
  return(result)
}

#' Check a release manifest before downloading files
#' @keywords internal
.cog_check_release_files <- function(files, vintage) {
  required <- c("path", "key", "bytes", "md5")
  if (!all(required %in% names(files)) || !nrow(files))
    stop("Invalid release manifest.")
  if (anyNA(files) || anyDuplicated(files$path) || anyDuplicated(files$key))
    stop("Invalid release entries.")
  safe <- grepl("^[A-Za-z0-9_./=-]+$", files$path) & !grepl("(^/|(^|/)\\.\\.?(/|$))", files$path)
  if (!all(safe))
    stop("Unsafe release path.")
  prefix <- ifelse(grepl("^(raw|native)/", files$path), "data_raw", "data_processed")
  expected <- paste(prefix, vintage, files$path, sep = "/")
  if (!identical(as.character(files$key), expected))
    stop("Unexpected S3 release keys.")
  if (!all(grepl("^[a-f0-9]{32}$", files$md5)) || any(!is.finite(as.numeric(files$bytes)) |
    as.numeric(files$bytes) < 0))
    stop("Invalid release checksums or sizes.")
  if (!all(c("manifest.json", "coverage.csv", "harmonized_variables.csv", "raw_variables.csv") %in%
    files$path)) {
    stop("Incomplete release manifest.")
  }
  return(invisible(TRUE))
}

#' Download a prepared Census finance release from S3
#'
#' Downloads a complete release into the same local layout used by [read_cog()].
#' Every file is checked against the release manifest before the local latest
#' pointer changes. Public access uses HTTPS and needs no AWS credentials.
#' Authenticated access uses credentials available to the AWS CLI in this R process.
#'
#' @param data_dir Local COG data root.
#' @param vintage Release name or `"latest"`.
#' @param s3_bucket Bucket containing `data_raw/` and `data_processed/`.
#' @param region AWS region.
#' @param anonymous Use public HTTPS access. Set `FALSE` for authenticated AWS CLI access.
#' @return The completed local vintage directory, invisibly.
#' @export
#' @examples
#' \dontrun{
#' download_cog_snapshot(data_dir = "data/cog")
#' get_government_taxes(variables = "Property_Tax", years = 2024)
#' }
download_cog_snapshot <- function(data_dir = "data/cog", vintage = "latest", s3_bucket = "cori.data.cog",
  region = "us-east-1", anonymous = TRUE) {
  if (!grepl("^[a-z0-9][a-z0-9.-]+$", s3_bucket) || !grepl("^[a-z0-9-]+$", region))
    stop("Invalid bucket or region.")
  base <- paste0("https://s3.", region, ".amazonaws.com/", s3_bucket, "/")
  pointer <- tempfile("cog-pointer-")
  manifest_file <- tempfile("cog-files-", fileext = ".csv")
  on.exit(unlink(c(pointer, manifest_file)), add = TRUE)
  if (vintage == "latest") {
    if (anonymous)
      utils::download.file(paste0(base, "data_processed/_LATEST"), pointer, quiet = TRUE)
    else .cog_aws(c("s3", "cp", paste0("s3://", s3_bucket, "/data_processed/_LATEST"),
      pointer, "--region", region, "--only-show-errors"))
    vintage <- readLines(pointer, n = 1, warn = FALSE)
  }
  if (length(vintage) != 1 || !grepl("^[A-Za-z0-9_-][A-Za-z0-9_.-]*$", vintage))
    stop("Invalid vintage.")
  if (!startsWith(vintage, "vintage_"))
    vintage <- paste0("vintage_", vintage)
  manifest_key <- paste0("data_processed/", vintage, "/_FILES.csv")
  if (anonymous)
    utils::download.file(paste0(base, manifest_key), manifest_file, quiet = TRUE)
  else .cog_aws(c("s3", "cp", paste0("s3://", s3_bucket, "/", manifest_key), manifest_file,
    "--region", region, "--only-show-errors"))
  files <- utils::read.csv(manifest_file, colClasses = "character")
  .cog_check_release_files(files, vintage)
  parent <- file.path(data_dir, "data_processed")
  dir.create(parent, recursive = TRUE, showWarnings = FALSE)
  final <- file.path(parent, vintage)
  if (dir.exists(final)) {
    hashes <- unname(tools::md5sum(file.path(final, files$path)))
    if (!identical(hashes, files$md5))
      stop("Existing local vintage differs from S3; use a separate data directory.")
    .cog_set_latest(parent, vintage)
    return(invisible(final))
  }
  out <- tempfile(paste0(vintage, ".downloading-"), tmpdir = parent)
  dir.create(out)
  on.exit(unlink(out, recursive = TRUE), add = TRUE)
  if (anonymous) {
    for (i in seq_len(nrow(files))) {
      target <- file.path(out, files$path[i])
      dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
      utils::download.file(paste0(base, files$key[i]), target, mode = "wb", quiet = TRUE)
    }
  }
  else {
    for (prefix in c("data_raw", "data_processed")) {
      .cog_aws(c("s3", "sync", paste0("s3://", s3_bucket, "/", prefix, "/", vintage,
        "/"), out, "--region", region, "--only-show-errors", "--no-progress", "--checksum-mode",
        "ENABLED"))
    }
  }
  if (!identical(unname(tools::md5sum(file.path(out, files$path))), files$md5))
    stop("Downloaded file checksum mismatch.")
  if (!all(file.info(file.path(out, files$path))$size == as.numeric(files$bytes)))
    stop("Downloaded file size mismatch.")
  extra <- setdiff(list.files(out, recursive = TRUE), c(files$path, "_FILES.csv"))
  if (length(extra))
    stop("Unexpected files in the downloaded release.")
  if (!all(.cog_validate_path(out)$passed))
    stop("Downloaded snapshot validation failed.")
  file.copy(manifest_file, file.path(out, "_FILES.csv"), overwrite = TRUE)
  if (!file.rename(out, final))
    stop("Could not finalize downloaded vintage.")
  .cog_set_latest(parent, vintage)
  return(invisible(final))
}

#' Publish a validated Census finance release to S3
#'
#' Uploads native and raw records under `data_raw/`, and harmonized records and
#' metadata under `data_processed/`. It refuses to overwrite an existing vintage.
#' A fresh authenticated download verifies the uploaded files before `_LATEST`
#' is updated. No bucket policy or public-access setting is changed.
#'
#' @inheritParams download_cog_snapshot
#' @return A release manifest, invisibly.
#' @export
#' @examples
#' \dontrun{write_cog_to_s3(vintage = "census_2026_07_v3")}
write_cog_to_s3 <- function(data_dir = "data/cog", vintage = "latest", s3_bucket = "cori.data.cog",
  region = "us-east-1") {
  path <- .cog_snapshot(data_dir, vintage)
  vintage <- basename(path)
  if (!grepl("^[a-z0-9][a-z0-9.-]+$", s3_bucket) || !grepl("^[a-z0-9-]+$", region))
    stop("Invalid bucket or region.")
  if (!all(.cog_validate_path(path)$passed))
    stop("Local snapshot validation failed.")
  .cog_aws(c("s3api", "head-bucket", "--bucket", s3_bucket, "--region", region))
  for (prefix in c("data_raw", "data_processed")) {
    result <- .cog_aws(c("s3api", "list-objects-v2", "--bucket", s3_bucket, "--prefix",
      paste0(prefix, "/", vintage, "/"), "--max-keys", "1", "--region", region, "--output",
      "json"))
    if (jsonlite::fromJSON(paste(result, collapse = "\n"))$KeyCount > 0)
      stop("S3 vintage already contains objects; choose a new release name.")
  }
  relative <- list.files(path, recursive = TRUE)
  relative <- setdiff(relative, "_FILES.csv")
  allowed <- grepl("^(raw|native|harmonized|directory|coverage)/year=[0-9]{4}/[^/]+\\.parquet$",
    relative) | relative %in% c("coverage.csv", "manifest.json", "geography_reference.parquet",
    "validation.csv", "formula_audit.csv", "harmonization_rules.csv", "harmonization_rules_appendix_c.csv",
    "harmonized_variables.csv", "raw_variables.csv", "source_archives.csv", "source_checksums.csv",
    "source_files.csv", "source_repairs.csv")
  if (!all(allowed))
    stop("Unexpected local release files; inspect before publishing.")
  prefix <- ifelse(grepl("^(raw|native)/", relative), "data_raw", "data_processed")
  files <- data.frame(path = relative, key = paste(prefix, vintage, relative, sep = "/"),
    bytes = file.info(file.path(path, relative))$size, md5 = unname(tools::md5sum(file.path(path,
      relative))))
  .cog_check_release_files(files, vintage)
  staging <- file.path(data_dir, "s3_publish", vintage)
  if (dir.exists(staging))
    stop("Local publish staging exists; review it before retrying.")
  for (i in seq_len(nrow(files))) {
    target <- file.path(staging, files$key[i])
    dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
    if (!file.copy(file.path(path, files$path[i]), target))
      stop("Could not stage release file.")
  }
  .cog_aws(c("s3", "sync", staging, paste0("s3://", s3_bucket, "/"), "--region", region,
    "--only-show-errors", "--no-progress", "--checksum-algorithm", "SHA256"))
  manifest_file <- file.path(data_dir, "s3_publish", paste0(vintage, "_FILES.csv"))
  utils::write.csv(files, manifest_file, row.names = FALSE)
  .cog_aws(c("s3", "cp", manifest_file, paste0("s3://", s3_bucket, "/data_processed/", vintage,
    "/_FILES.csv"), "--region", region, "--only-show-errors"))
  verification_dir <- file.path(data_dir, "s3_verify")
  download_cog_snapshot(verification_dir, vintage, s3_bucket, region, anonymous = FALSE)
  pointer <- file.path(data_dir, "s3_publish", "_LATEST")
  writeLines(vintage, pointer)
  .cog_aws(c("s3", "cp", pointer, paste0("s3://", s3_bucket, "/data_processed/_LATEST"),
    "--region", region, "--only-show-errors"))
  return(invisible(files))
}


#' Update a completed local release pointer
#' @keywords internal
.cog_set_latest <- function(parent, vintage) {
  pointer <- tempfile("latest-", tmpdir = parent)
  on.exit(unlink(pointer), add = TRUE)
  writeLines(vintage, pointer)
  if (!file.rename(pointer, file.path(parent, "_LATEST"))) stop("Could not update local latest pointer.")
  return(invisible(TRUE))
}
