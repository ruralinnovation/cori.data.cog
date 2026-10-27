# Synthetic data for the vignette and integration checks
# These governments and amounts are illustrative, not Census observations.

#' Create a small example vintage
#' @keywords internal
.cog_example_data <- function() {
  source_dir <- tempfile("cog-example-source-")
  data_dir <- tempfile("cog-example-data-")
  dir.create(source_dir)
  on.exit(unlink(source_dir, recursive = TRUE), add = TRUE)
  ids <- c("501027000001", "502027000002", "504027000003")
  names <- c("Example County", "Example Town", "Example District")
  directory <- paste0(ids, sprintf("%-64s", names), strrep(" ", 70))
  writeLines(directory, file.path(source_dir, "directory.txt"))
  items <- data.frame(id = ids[c(1, 2, 3, 1, 1, 2)], code = c("T01", "T01", "A91", "T40",
    "T41", "T53"), value = c(120, 80, 30, 5, 2, 11))
  writeLines(paste0(items$id, items$code, sprintf("%12d", items$value), "2024R"), file.path(source_dir,
    "finance.txt"))
  path <- file.path(data_dir, "data_processed", "vintage_example")
  row <- data.frame(year = 2024, layout = "pid", finance_a = "finance.txt", finance_b = NA_character_,
    finance_c = NA_character_, directory = "directory.txt")
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  coverage <- .cog_modern(con, row, source_dir, path, .cog_dictionary("harmonized_variables.csv"),
    .cog_dictionary("harmonization_rules.csv"))
  for (file in c("harmonized_variables.csv", "raw_variables.csv")) {
    file.copy(system.file("extdata", file, package = "cori.data.cog"), file.path(path,
      file))
  }
  utils::write.csv(row, file.path(path, "source_files.csv"), row.names = FALSE)
  utils::write.csv(coverage, file.path(path, "coverage.csv"), row.names = FALSE)
  jsonlite::write_json(list(schema_version = 2L, synthetic = TRUE), file.path(path, "manifest.json"),
    auto_unbox = TRUE)
  writeLines("vintage_example", file.path(dirname(path), "_LATEST"))
  return(data_dir)
}
