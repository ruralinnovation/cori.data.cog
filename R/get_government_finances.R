#' Get Government Revenue
#'
#' Selects the revenue family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_revenue(years = 2022, geoids = "50027")}
get_government_revenue <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL,
  geoids = NULL, government_types = NULL, aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "revenue", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the revenue family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}

#' Get Government Expenditures
#'
#' Selects the expenditure family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_expenditures(years = 2022, geoids = "50027")}
get_government_expenditures <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL,
  geoids = NULL, government_types = NULL, aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "expenditure", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the expenditure family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}

#' Get Government Taxes
#'
#' Selects the taxes family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_taxes(years = 2022, geoids = "50027")}
get_government_taxes <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL,
  geoids = NULL, government_types = NULL, aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "taxes", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the taxes family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}

#' Get Government Service Charges
#'
#' Selects the service_charges family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_service_charges(years = 2022, geoids = "50027")}
get_government_service_charges <- function(layer = c("harmonized", "raw"), variables = NULL,
  years = NULL, geoids = NULL, government_types = NULL, aggregation = c("entity", "county",
    "government_type"), data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "service_charges", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the service_charges family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}

#' Get Government Debt
#'
#' Selects the debt family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_debt(years = 2022, geoids = "50027")}
get_government_debt <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL,
  geoids = NULL, government_types = NULL, aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "debt", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the debt family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}

#' Get Government Cash and Security Holdings
#'
#' Selects the assets family without renaming or rescaling source variables.
#' @inheritParams read_cog
#' @return A tidy data frame; see [read_cog()] for columns and aggregation rules.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' \dontrun{get_government_assets(years = 2022, geoids = "50027")}
get_government_assets <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL,
  geoids = NULL, government_types = NULL, aggregation = c("entity", "county", "government_type"),
  data_dir = "data/cog", vintage = "latest", max_rows = 1e+06) {
  layer <- match.arg(layer)
  dictionary <- get_cog_codebook(layer, "assets", data_dir, vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Variable outside the assets family.")
  return(read_cog(layer, variables, years, geoids, government_types, aggregation, data_dir,
    vintage, max_rows))
}
