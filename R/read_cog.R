#' Read Census finance indicators
#'
#' Returns tidy data from a local vintage. Raw historical names and current
#' item codes are unchanged; harmonized names follow the full Willamette
#' dictionary. Both layers use thousands of nominal dollars.
#'
#' @param layer `"harmonized"` or `"raw"`.
#' @param variables Exact source or harmonized indicator names; `NULL` selects all.
#' @param years Integer years; `NULL` selects all available years.
#' @param geoids Five-character county FIPS codes.
#' @param government_types Census types: 0 state, 1 county, 2 municipality,
#'   3 township, 4 special district, 5 school district, 6 federal.
#' @param aggregation `"entity"`, `"county"`, or `"government_type"`.
#'   The latter returns county totals separately for each government type.
#' @param data_dir Local COG data root.
#' @param vintage Release name or `"latest"`.
#' @param max_rows Optional maximum rows to collect in R. The default `Inf`
#'   returns the complete requested result without a row cap. A finite limit
#'   stops an oversized query without truncation. Large results must fit in
#'   memory; use narrower queries or export batches when needed.
#' @return A data frame with `year`, `variable`, `value`, and government or
#'   county identifiers. Entity rows include source identifiers and provenance.
#'   Aggregated rows include `n_records` and `n_reported`; any missing included
#'   value makes the sum missing. For raw item years, an absent item also counts
#'   as missing for an included government. Entity reads retain only observed items.
#' @details County sums include types 1 through 5 with assigned county FIPS.
#'   These are sums of records, not Census weighted population estimates or
#'   consolidated county accounts. Intergovernmental transfers can be counted
#'   more than once. A government's location does not define its service area.
#' @seealso [get_cog_codebook()], [get_cog_coverage()], [read_cog_source()]
#' @export
#' @examples
#' \dontrun{
#' read_cog(variables = "Total_Revenue", years = 2022, geoids = "50027")
#' read_cog(layer = "raw", variables = "T01", years = 2022)
#' }
read_cog <- function(layer = c("harmonized", "raw"), variables = NULL, years = NULL, geoids = NULL,
  government_types = NULL, aggregation = c("entity", "county", "government_type"), data_dir = "data/cog",
  vintage = "latest", max_rows = Inf) {
  layer <- match.arg(layer)
  aggregation <- match.arg(aggregation)
  path <- .cog_snapshot(data_dir, vintage)
  coverage <- utils::read.csv(file.path(path, "coverage.csv"), stringsAsFactors = FALSE)
  if (!is.null(years) && any(!years %in% coverage$year))
    stop("Requested years are not in this vintage.")
  selected <- if (is.null(years))
    coverage$year
  else unique(years)
  dictionary <- get_cog_codebook(layer, data_dir = data_dir, vintage = vintage)
  if (is.null(variables))
    variables <- dictionary$variable
  if (any(!variables %in% dictionary$variable))
    stop("Unknown variables: ", paste(setdiff(variables, dictionary$variable), collapse = ", "))
  variables <- unique(variables)
  if (!is.null(geoids) && (!is.character(geoids) || any(!grepl("^[0-9]{5}$", geoids))))
    stop("geoids must be five-character county FIPS codes.")
  if (!is.null(government_types) && any(!government_types %in% 0:6))
    stop("Unknown government type.")
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  predicates <- character()
  if (!is.null(geoids))
    predicates <- c(predicates, .cog_in("geoid", geoids))
  if (!is.null(government_types))
    predicates <- c(predicates, .cog_in("government_type", government_types))
  if (aggregation != "entity")
    predicates <- c(predicates, "geoid IS NOT NULL", "government_type IN ('1','2','3','4','5')")
  queries <- lapply(selected, function(year) {
    return(.cog_year_query(con, path, year, layer, variables, predicates, complete_raw = aggregation !=
      "entity"))
  })
  queries <- Filter(Negate(is.null), queries)
  if (!length(queries)) {
    return(data.frame(year = integer(), variable = character(), value = numeric(), geoid = character()))
  }
  query <- paste(queries, collapse = " UNION ALL ")
  if (aggregation != "entity") {
    keys <- c("geoid", if (aggregation == "government_type") "government_type", "year",
      "variable")
    key_sql <- paste(keys, collapse = ", ")
    query <- paste0("SELECT ", key_sql, ", CASE WHEN count(value)=count(*) THEN sum(value) END AS value, ",
      "count(*) n_records, count(value) n_reported FROM (", query, ") GROUP BY ", key_sql)
  }
  out <- .cog_collect(con, query, max_rows)
  attr(out, "vintage") <- basename(path)
  attr(out, "layer") <- layer
  attr(out, "unit") <- "thousands of nominal dollars"
  return(out)
}

#' Build a membership predicate
#' @keywords internal
.cog_in <- function(column, values) {
  if (!length(values))
    return("FALSE")
  return(paste0(.cog_name(column), " IN (", paste(.cog_string(as.character(values)), collapse = ","),
    ")"))
}

#' Compose one partition query
#' @keywords internal
.cog_year_query <- function(con, path, year, layer, variables, predicates, complete_raw = FALSE) {
  meta <- c("source_id", "government_id", "government_type", "government_name", "geoid",
    "geoid_basis", "geoid_reference_year", "year", "source_row", "source_file")
  partition <- paste0("year=", year)
  parquet <- function(file) paste0("read_parquet(", .cog_string(file), ", hive_partitioning=false)")
  h <- parquet(file.path(path, "harmonized", partition, "part-0.parquet"))
  if (layer == "harmonized") {
    available <- DBI::dbGetQuery(con, paste0("DESCRIBE SELECT * FROM ", h))$column_name
    vars <- intersect(variables, available)
    if (!length(vars))
      return(NULL)
    base <- paste0("SELECT ", paste(.cog_name(c(meta, vars)), collapse = ","), " FROM ",
      h)
    if (length(predicates))
      base <- paste(base, "WHERE", paste(predicates, collapse = " AND "))
    query <- paste0("SELECT *, NULL::VARCHAR flag FROM (", base, ") UNPIVOT INCLUDE NULLS (value FOR variable IN (",
      paste(.cog_name(vars), collapse = ","), "))")
  }
  else if (file.exists(file.path(path, "native", partition, "a.parquet"))) {
    sources <- utils::read.csv(file.path(path, "source_files.csv"), stringsAsFactors = FALSE)
    pieces <- list()
    for (part in c("a", "b", "c")) {
      raw <- parquet(file.path(path, "native", partition, paste0(part, ".parquet")))
      available <- DBI::dbGetQuery(con, paste0("DESCRIBE SELECT * FROM ", raw))$column_name
      vars <- intersect(variables, trimws(available))
      if (!length(vars))
        next
      original <- available[match(vars, trimws(available))]
      meta_select <- paste0("h.", .cog_name(meta))
      meta_select[meta == "source_row"] <- "r.source_row"
      file <- sources[sources$year == year, paste0("finance_", part)]
      meta_select[meta == "source_file"] <- paste0(.cog_string(basename(file)), " AS source_file")
      base <- paste0("SELECT ", paste(meta_select, collapse = ","), ",", paste0("cast(r.",
        .cog_name(original), " AS DOUBLE) AS ", .cog_name(vars), collapse = ","), " FROM ",
        raw, " r JOIN ", h, " h ON r.ID = h.source_id")
      if (length(predicates))
        base <- paste(base, "WHERE", paste(predicates, collapse = " AND "))
      pieces[[part]] <- paste0("SELECT *, NULL::VARCHAR flag FROM (", base, ") UNPIVOT INCLUDE NULLS (value FOR variable IN (",
        paste(.cog_name(vars), collapse = ","), "))")
    }
    if (!length(pieces))
      return(NULL)
    query <- paste(pieces, collapse = " UNION ALL ")
  }
  else {
    raw <- parquet(file.path(path, "raw", partition, "items.parquet"))
    if (complete_raw) {
      available <- DBI::dbGetQuery(con, paste0("SELECT DISTINCT variable FROM ", raw))$variable
      vars <- intersect(variables, available)
      if (!length(vars))
        return(NULL)
      selected <- paste0("(VALUES ", paste0("(", .cog_string(vars), ")", collapse = ","),
        ") AS codes(variable)")
      base <- paste0("SELECT ", paste0("h.", .cog_name(setdiff(meta, "source_row")),
        collapse = ","), ", r.source_row, codes.variable, r.value, r.flag FROM ", h,
        " h CROSS JOIN ", selected, " LEFT JOIN ", raw, " r ON h.source_id=r.source_id AND codes.variable=r.variable")
    }
    else {
      base <- paste0("SELECT ", paste0("h.", .cog_name(setdiff(meta, "source_row")),
        collapse = ","), ", r.source_row, r.variable, r.value, r.flag FROM ", raw,
        " r JOIN ", h, " h ON r.source_id = h.source_id WHERE ", .cog_in("variable",
         variables))
    }
    query <- paste0("SELECT ", paste(.cog_name(meta), collapse = ","), ", variable, value, flag FROM (",
      base, ")")
    if (length(predicates))
      query <- paste(query, "WHERE", paste(predicates, collapse = " AND "))
  }
  return(paste0("(", query, ")"))
}

#' Collect a bounded query
#' @keywords internal
.cog_collect <- function(con, query, max_rows) {
  if (!is.numeric(max_rows) || length(max_rows) != 1 || is.na(max_rows) || max_rows < 1)
    stop("max_rows must be a positive number or Inf.")
  if (is.finite(max_rows)) {
    n <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM (", query, ")"))$n
    if (n > max_rows)
      stop("Query would return ", n, " rows, exceeding max_rows = ", max_rows,
        ". Narrow the request or use max_rows = Inf to collect the complete result.")
  }
  return(DBI::dbGetQuery(con, query))
}

#' Read a native Census source table
#'
#' Returns all original fields as stored, including historical flags and
#' weights or current item records with the original fixed-width source text.
#' Historical financial values remain character strings in this native view.
#'
#' @param year One source year.
#' @param part Historical file `"a"`, `"b"`, or `"c"`; ignored for item files.
#' @inheritParams read_cog
#' @return A data frame containing the native Census fields.
#' @export
read_cog_source <- function(year, part = c("a", "b", "c"), data_dir = "data/cog", vintage = "latest",
  max_rows = Inf) {
  part <- match.arg(part)
  if (length(year) != 1 || is.na(year) || !grepl("^[0-9]{4}$", as.character(year)))
    stop("Supply one source year.")
  path <- .cog_snapshot(data_dir, vintage)
  file <- if (file.exists(file.path(path, "native", paste0("year=", year), "a.parquet")))
    file.path(path, "native", paste0("year=", year), paste0(part, ".parquet"))
  else file.path(path, "raw", paste0("year=", year), "items.parquet")
  if (!file.exists(file))
    stop("Source year not found.")
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  return(.cog_collect(con, paste0("SELECT * FROM read_parquet(", .cog_string(file), ", hive_partitioning=false)"),
    max_rows))
}

#' Read the government directory
#' @inheritParams read_cog
#' @return Directory records, including original directory lines for item years.
#' @export
get_cog_directory <- function(years = NULL, data_dir = "data/cog", vintage = "latest", max_rows = Inf) {
  path <- .cog_snapshot(data_dir, vintage)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  query <- paste0("SELECT * FROM read_parquet(", .cog_string(file.path(path, "directory",
    "*", "*.parquet")), ", union_by_name=true, hive_partitioning=false)")
  if (!is.null(years))
    query <- paste(query, "WHERE", .cog_in("year", years))
  return(.cog_collect(con, query, max_rows))
}
