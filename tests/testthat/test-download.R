# Download recovery ----

.cog_download_fixture <- function() {
  source <- .cog_example_data()
  path <- file.path(source, "data_processed", "vintage_example")
  relative <- list.files(path, recursive = TRUE)
  prefix <- ifelse(grepl("^(raw|native)/", relative), "data_raw", "data_processed")
  files <- data.frame(path = relative,
    key = paste(prefix, "vintage_example", relative, sep = "/"),
    bytes = file.info(file.path(path, relative))$size,
    md5 = unname(tools::md5sum(file.path(path, relative))))
  utils::write.csv(files, file.path(path, "_FILES.csv"), row.names = FALSE)
  state <- new.env(parent = emptyenv())
  state$calls <- character()
  state$fail <- character()
  state$corrupt <- character()
  state$remaining <- 0L
  transfer <- function(key, target, s3_bucket, region, anonymous) {
    state$calls <- c(state$calls, key)
    if (key %in% state$fail && state$remaining > 0L) {
      state$remaining <- state$remaining - 1L
      writeLines("incomplete transfer", target)
      stop("Simulated connection failure.")
    }
    relative <- sub("^(data_raw|data_processed)/vintage_example/", "", key)
    origin <- if (key == "data_processed/_LATEST") file.path(dirname(path), "_LATEST") else
      file.path(path, relative)
    if (key %in% state$corrupt) writeLines("damaged content", target) else
      if (!file.copy(origin, target, overwrite = TRUE)) stop("Fixture copy failed.")
    return(invisible(TRUE))
  }
  return(list(source = source, path = path, files = files, state = state, transfer = transfer))
}

test_that("failed downloads retain verified files and resume without partial results", {
  fixture <- .cog_download_fixture()
  dest <- tempfile("cog-download-")
  on.exit(unlink(c(fixture$source, dest), recursive = TRUE))
  local_mocked_bindings(.cog_download_file = fixture$transfer)
  parent <- file.path(dest, "data_processed")
  dir.create(parent, recursive = TRUE)
  writeLines("vintage_previous", file.path(parent, "_LATEST"))
  fixture$state$fail <- fixture$files$key[3]
  fixture$state$remaining <- 1L
  old_timeout <- getOption("timeout")
  expect_error(download_cog_snapshot(dest, quiet = TRUE, max_attempts = 1), "Verified files are retained")
  expect_identical(getOption("timeout"), old_timeout)
  expect_identical(readLines(file.path(parent, "_LATEST")), "vintage_previous")
  expect_false(dir.exists(file.path(parent, "vintage_example")))
  partial <- file.path(parent, "vintage_example.downloading")
  expect_true(file.exists(file.path(partial, fixture$files$path[1])))
  expect_true(file.exists(paste0(file.path(partial, fixture$files$path[3]), ".part")))
  # A damaged completed file must also be replaced during recovery.
  writeLines("damaged cached file", file.path(partial, fixture$files$path[2]))
  fixture$state$calls <- character()
  messages <- character()
  final <- withCallingHandlers(download_cog_snapshot(dest), message = function(m) {
    messages <<- c(messages, conditionMessage(m))
    invokeRestart("muffleMessage")
  })
  expect_true(any(grepl("Reusing 1 verified files", messages, fixed = TRUE)))
  expect_true(any(grepl("Download complete", messages, fixed = TRUE)))
  expect_false(fixture$files$key[1] %in% fixture$state$calls)
  expect_true(all(fixture$files$key[-1] %in% fixture$state$calls))
  expect_identical(unname(tools::md5sum(file.path(final, fixture$files$path))), fixture$files$md5)
  expect_true(all(.cog_validate_path(final)$passed))
  expect_false(dir.exists(partial))
  expect_identical(readLines(file.path(parent, "_LATEST")), "vintage_example")
  fixture$state$calls <- character()
  expect_silent(download_cog_snapshot(dest, quiet = TRUE))
  expect_false(any(fixture$files$key %in% fixture$state$calls))
  writeLines("damaged final file", file.path(final, fixture$files$path[1]))
  expect_error(download_cog_snapshot(dest, quiet = TRUE), "Existing local vintage differs")
})

test_that("transient transfers retry and bad remote checksums never become a release", {
  fixture <- .cog_download_fixture()
  dest <- tempfile("cog-retry-")
  bad_dest <- tempfile("cog-checksum-")
  on.exit(unlink(c(fixture$source, dest, bad_dest), recursive = TRUE))
  local_mocked_bindings(.cog_download_file = fixture$transfer)
  fixture$state$fail <- fixture$files$key[1]
  fixture$state$remaining <- 1L
  expect_silent(download_cog_snapshot(dest, quiet = TRUE, max_attempts = 2))
  expect_equal(sum(fixture$state$calls == fixture$files$key[1]), 2)
  fixture$state$corrupt <- fixture$files$key[1]
  expect_error(download_cog_snapshot(bad_dest, quiet = TRUE, max_attempts = 1), "checksum mismatch")
  expect_false(file.exists(file.path(bad_dest, "data_processed", "_LATEST")))
  expect_false(dir.exists(file.path(bad_dest, "data_processed", "vintage_example")))
})

test_that("recovery refuses to mix sources or changed manifests", {
  fixture <- .cog_download_fixture()
  dest <- tempfile("cog-manifest-")
  on.exit(unlink(c(fixture$source, dest), recursive = TRUE))
  local_mocked_bindings(.cog_download_file = fixture$transfer)
  fixture$state$fail <- fixture$files$key[2]
  fixture$state$remaining <- 1L
  expect_error(download_cog_snapshot(dest, quiet = TRUE, max_attempts = 1), "Simulated connection failure")
  expect_error(download_cog_snapshot(dest, s3_bucket = "other.bucket", quiet = TRUE), "different source or manifest")
  files <- fixture$files
  files$md5[1] <- strrep("0", 32)
  utils::write.csv(files, file.path(fixture$path, "_FILES.csv"), row.names = FALSE)
  expect_error(download_cog_snapshot(dest, quiet = TRUE), "different source or manifest")
  expect_false(file.exists(file.path(dest, "data_processed", "_LATEST")))
})

test_that("download options fail before transfers when invalid", {
  for (attempts in list(0, -1, NA, Inf, 1.5, "3", c(1, 2)))
    expect_error(download_cog_snapshot(max_attempts = attempts), "positive whole number")
  expect_error(download_cog_snapshot(quiet = NA), "TRUE or FALSE")
  expect_error(download_cog_snapshot(anonymous = "yes"), "TRUE or FALSE")
  expect_error(download_cog_snapshot(vintage = character()), "Invalid vintage")
})
