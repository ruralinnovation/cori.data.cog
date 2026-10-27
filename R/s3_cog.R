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
  if (any(files$path == "_FILES.csv" | grepl("\\.part$", files$path)))
    stop("Reserved release path.")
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

# Download transport and recovery ----

#' Transfer one release object
#' @keywords internal
.cog_download_file <- function(key, target, s3_bucket, region, anonymous) {
  if (anonymous) {
    url <- paste0("https://s3.", region, ".amazonaws.com/", s3_bucket, "/", key)
    status <- utils::download.file(url, target, mode = "wb", quiet = TRUE)
    if (status != 0) stop("Download failed.")
  } else {
    .cog_aws(c("s3", "cp", paste0("s3://", s3_bucket, "/", key), target,
      "--region", region, "--only-show-errors"))
  }
  return(invisible(TRUE))
}

#' Check one local release object
#' @keywords internal
.cog_file_matches <- function(path, bytes, md5) {
  return(file.exists(path) && !dir.exists(path) &&
    isTRUE(file.info(path)$size == as.numeric(bytes)) &&
    identical(unname(tools::md5sum(path)), as.character(md5)))
}

#' Retry a transfer and verify its contents
#' @keywords internal
.cog_fetch <- function(key, target, s3_bucket, region, anonymous, max_attempts, quiet,
  bytes = NULL, md5 = NULL) {
  for (attempt in seq_len(max_attempts)) {
    result <- tryCatch({
      suppressWarnings(.cog_download_file(key, target, s3_bucket, region, anonymous))
      if (!is.null(md5) && !.cog_file_matches(target, bytes, md5))
        stop("File size or checksum mismatch.")
      TRUE
    }, error = function(e) conditionMessage(e))
    if (isTRUE(result)) return(invisible(TRUE))
    if (attempt < max_attempts) {
      if (!quiet) message("Retrying ", basename(key), " (attempt ", attempt + 1L,
        " of ", max_attempts, ").")
      Sys.sleep(min(attempt, 5))
    }
  }
  stop("Could not download ", key, " after ", max_attempts, " attempt(s): ", result,
    " Verified files are retained. Run download_cog_snapshot() again to resume.", call. = FALSE)
}

#' Download a prepared Census finance release from S3
#'
#' Downloads a complete release into the same local layout used by [read_cog()].
#' Every file is checked against the release manifest before the local latest
#' pointer changes. Public access uses HTTPS and needs no AWS credentials.
#' Authenticated access uses credentials available to the AWS CLI in this R process.
#'
#' Progress reports completed files and verified bytes. Interrupted downloads
#' retain verified files in a `.downloading` directory beside the final release.
#' Run the same command again to resume. Incomplete or damaged files are
#' downloaded again in full; recovery does not resume partway through a file.
#' A changed source or manifest cannot be mixed with a partial release.
#' Only one download can write to a data directory at a time. Use a local disk
#' with file-lock support. The transfer timeout is at least 300 seconds, and the
#' previous R timeout option is restored on exit.
#'
#' @param data_dir Local COG data root.
#' @param vintage Release name or `"latest"`.
#' @param s3_bucket Bucket containing `data_raw/` and `data_processed/`.
#' @param region AWS region.
#' @param anonymous Use public HTTPS access. Set `FALSE` for authenticated AWS CLI access.
#' @param quiet Suppress download progress and retry messages.
#' @param max_attempts Maximum transfer attempts per file, including the first attempt.
#' @return The completed local vintage directory, invisibly.
#' @export
#' @examples
#' \dontrun{
#' download_cog_snapshot(data_dir = "data/cog")
#' get_government_taxes(variables = "Property_Tax", years = 2024)
#' }
download_cog_snapshot <- function(data_dir = "data/cog", vintage = "latest", s3_bucket = "cori.data.cog",
  region = "us-east-1", anonymous = TRUE, quiet = FALSE, max_attempts = 3L) {
  if (length(s3_bucket) != 1L || is.na(s3_bucket) ||
    !grepl("^[a-z0-9][a-z0-9.-]+$", s3_bucket) || length(region) != 1L || is.na(region) ||
    !grepl("^[a-z0-9-]+$", region)) stop("Invalid bucket or region.")
  if (length(vintage) != 1L || is.na(vintage) ||
    !grepl("^[A-Za-z0-9_-][A-Za-z0-9_.-]*$", vintage)) stop("Invalid vintage.")
  if (!is.logical(anonymous) || length(anonymous) != 1L || is.na(anonymous) ||
    !is.logical(quiet) || length(quiet) != 1L || is.na(quiet))
    stop("anonymous and quiet must each be TRUE or FALSE.")
  if (!is.numeric(max_attempts) || length(max_attempts) != 1L || is.na(max_attempts) ||
    !is.finite(max_attempts) || max_attempts < 1 || max_attempts != floor(max_attempts) ||
    max_attempts > .Machine$integer.max) stop("max_attempts must be a positive whole number.")
  timeout <- options(timeout = max(300, getOption("timeout", 60)))
  on.exit(options(timeout), add = TRUE)
  parent <- file.path(data_dir, "data_processed")
  dir.create(parent, recursive = TRUE, showWarnings = FALSE)
  lock <- filelock::lock(file.path(parent, "_DOWNLOAD.lock"), timeout = 0)
  if (is.null(lock)) stop("Another download is using this data directory. Try again when it finishes.")
  on.exit(filelock::unlock(lock), add = TRUE)
  pointer <- tempfile("cog-pointer-")
  manifest_file <- tempfile("cog-files-", fileext = ".csv")
  on.exit(unlink(c(pointer, manifest_file)), add = TRUE)
  if (!quiet) message("Checking the Census finance release manifest.")
  if (vintage == "latest") {
    .cog_fetch("data_processed/_LATEST", pointer, s3_bucket, region, anonymous, max_attempts, quiet)
    vintage <- readLines(pointer, n = 1, warn = FALSE)
  }
  if (length(vintage) != 1L || is.na(vintage) ||
    !grepl("^[A-Za-z0-9_-][A-Za-z0-9_.-]*$", vintage)) stop("Invalid vintage.")
  if (!startsWith(vintage, "vintage_")) vintage <- paste0("vintage_", vintage)
  .cog_fetch(paste0("data_processed/", vintage, "/_FILES.csv"), manifest_file,
    s3_bucket, region, anonymous, max_attempts, quiet)
  files <- utils::read.csv(manifest_file, colClasses = "character")
  .cog_check_release_files(files, vintage)
  final <- file.path(parent, vintage)
  if (dir.exists(final)) {
    valid <- vapply(seq_len(nrow(files)), function(i)
      .cog_file_matches(file.path(final, files$path[i]), files$bytes[i], files$md5[i]), logical(1))
    if (!all(valid)) stop("Existing local vintage differs from S3; use a separate data directory.")
    .cog_set_latest(parent, vintage)
    if (!quiet) message("Verified the complete cached release: ", vintage, ".")
    return(invisible(final))
  }
  out <- paste0(final, ".downloading")
  state_file <- paste0(out, ".rds")
  state <- list(bucket = s3_bucket, region = region, vintage = vintage, files = files)
  if (file.exists(state_file)) {
    saved <- tryCatch(readRDS(state_file), error = function(e) NULL)
    if (!identical(saved, state))
      stop("The partial download has a different source or manifest. Use a separate data directory.")
  } else {
    if (dir.exists(out) && length(list.files(out, all.files = TRUE, no.. = TRUE)))
      stop("Partial download metadata is missing. Use a separate data directory.")
    staging_state <- tempfile("cog-state-", tmpdir = parent)
    on.exit(unlink(staging_state), add = TRUE)
    saveRDS(state, staging_state)
    if (!file.rename(staging_state, state_file)) stop("Could not save download recovery metadata.")
  }
  dir.create(out, showWarnings = FALSE)
  valid <- vapply(seq_len(nrow(files)), function(i)
    .cog_file_matches(file.path(out, files$path[i]), files$bytes[i], files$md5[i]), logical(1))
  total_bytes <- sum(as.numeric(files$bytes))
  completed_bytes <- sum(as.numeric(files$bytes[valid]))
  completed <- sum(valid)
  if (!quiet) message("Release ", vintage, ": ", nrow(files), " files, ",
    format(round(total_bytes / 1e6, 1), trim = TRUE), " MB. Reusing ", completed, " verified files.")
  for (i in seq_len(nrow(files))) {
    target <- file.path(out, files$path[i])
    partial <- paste0(target, ".part")
    if (!valid[i]) {
      dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
      .cog_fetch(files$key[i], partial, s3_bucket, region, anonymous, max_attempts, quiet,
        files$bytes[i], files$md5[i])
      if (file.exists(target)) unlink(target)
      if (!file.rename(partial, target)) stop("Could not save verified file: ", files$path[i])
      completed <- completed + 1L
      completed_bytes <- completed_bytes + as.numeric(files$bytes[i])
      if (!quiet) message(completed, "/", nrow(files), " files verified (",
        format(round(completed_bytes / 1e6, 1), trim = TRUE), "/",
        format(round(total_bytes / 1e6, 1), trim = TRUE), " MB): ", files$path[i])
    } else if (file.exists(partial)) unlink(partial)
  }
  extra <- setdiff(list.files(out, recursive = TRUE, all.files = TRUE), c(files$path, "_FILES.csv"))
  if (length(extra)) stop("Unexpected files in the downloaded release.")
  if (!quiet) message("Validating the complete snapshot.")
  if (!all(.cog_validate_path(out)$passed)) stop("Downloaded snapshot validation failed.")
  if (!file.copy(manifest_file, file.path(out, "_FILES.csv"), overwrite = TRUE))
    stop("Could not save the release manifest.")
  if (!file.rename(out, final)) stop("Could not finalize downloaded vintage.")
  unlink(state_file)
  .cog_set_latest(parent, vintage)
  if (!quiet) message("Download complete: ", final)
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
