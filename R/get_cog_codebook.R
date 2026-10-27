#' Get the Census finance codebook
#'
#' Names in the harmonized layer follow Willamette; raw names follow Census.
#' Revenue includes taxes and service charges. The codebook documents fields,
#' not whether every field is reported by every government in every year.
#'
#' @param layer `"harmonized"` or `"raw"`.
#' @param family Optional financial family filter.
#' @param data_dir Optional local data root. Supply this to use a vintage's dictionary.
#' @param vintage Release name or `"latest"`.
#' @return A data frame with variable, family, description, units and source formula.
#' @export
#' @examples
#' get_cog_codebook(family = "taxes")
get_cog_codebook <- function(layer = c("harmonized", "raw"), family = NULL, data_dir = NULL,
  vintage = "latest") {
  layer <- match.arg(layer)
  file <- paste0(layer, "_variables.csv")
  dta <- if (is.null(data_dir))
    .cog_dictionary(file)
  else utils::read.csv(file.path(.cog_snapshot(data_dir, vintage), file), stringsAsFactors = FALSE,
    check.names = FALSE)
  if (!is.null(family)) {
    if ("revenue" %in% family)
      family <- unique(c(family, "taxes", "service_charges"))
    dta <- dta[dta$family %in% family, , drop = FALSE]
  }
  rownames(dta) <- NULL
  return(dta)
}

#' Get the latest completed local vintage
#' @param data_dir Local COG data root.
#' @return A vintage tag.
#' @export
latest_cog_vintage <- function(data_dir = "data/cog") {
  file <- file.path(data_dir, "data_processed", "_LATEST")
  if (!file.exists(file))
    stop("No completed local vintage. Run build_cog_local().")
  return(readLines(file, warn = FALSE, n = 1))
}

#' Get source coverage and geographic assignment counts
#' @inheritParams read_cog
#' @return One row per year with source counts and county assignment counts.
#' @export
get_cog_coverage <- function(data_dir = "data/cog", vintage = "latest") {
  path <- .cog_snapshot(data_dir, vintage)
  counts <- utils::read.csv(file.path(path, "coverage.csv"), stringsAsFactors = FALSE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  geo <- DBI::dbGetQuery(con, paste0(paste0(
    "SELECT year, count(*) FILTER(WHERE geoid IS NOT NULL AND ",
    "government_type IN ('1','2','3','4','5')) county_assigned, count(*) ",
    "FILTER(WHERE geoid IS NULL AND government_type IN ",
    "('1','2','3','4','5')) local_unassigned, count(*) FILTER(WHERE ",
    "government_type NOT IN ('1','2','3','4','5')) other_government_types ",
    "FROM read_parquet("
  ),
    .cog_string(file.path(path, "harmonized", "*", "*.parquet")), ", hive_partitioning=false) GROUP BY year"))
  return(merge(counts, geo, by = "year", sort = TRUE))
}
