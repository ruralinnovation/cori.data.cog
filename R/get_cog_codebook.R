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
#' @param section Which part of the codebook to return: `"variables"` (the default),
#'   `"methodology"`, `"functions"`, or `"all"`.
#' @return For `"variables"`, a data frame with variable, family, description,
#'   units, source formula and source functions. For `"methodology"`, a data frame
#'   with `topic` and `description`. For `"functions"`, a data frame with
#'   `function`, `category` and `description`, covering every exported function.
#'   For `"all"`, a list containing those three data frames.
#' @details
#' Layer, family and vintage filters apply to the variable table. Methodology
#' and function descriptions document the installed package and are available
#' without downloading data. The methodology summarizes the package's
#' source, harmonization, missing-value and aggregation rules; consult variable
#' definitions and vintage coverage before comparing years.
#' @seealso [get_attribution()], [get_cog_coverage()], [read_cog()]
#' @export
#' @examples
#' get_cog_codebook(family = "taxes")
#' get_cog_codebook(section = "methodology")
#' get_cog_codebook(section = "functions")
#' book <- get_cog_codebook(family = "taxes", section = "all")
#' names(book)
get_cog_codebook <- function(layer = c("harmonized", "raw"), family = NULL, data_dir = NULL,
  vintage = "latest", section = c("variables", "methodology", "functions", "all")) {
  section <- match.arg(section)
  if (section %in% c("methodology", "functions"))
    return(.cog_dictionary(paste0("codebook_", section, ".csv")))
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
  if (section == "all") {
    return(list(variables = dta, methodology = .cog_dictionary("codebook_methodology.csv"),
      functions = .cog_dictionary("codebook_functions.csv")))
  }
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
