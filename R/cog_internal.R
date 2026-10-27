# Census finance query helpers
# Source identifiers and published monetary units are retained.

#' Quote a SQL string
#' @keywords internal
.cog_string <- function(x) {
  return(paste0("'", gsub("'", "''", x, fixed = TRUE), "'"))
}

#' Quote a SQL identifier
#' @keywords internal
.cog_name <- function(x) {
  return(paste0("\"", gsub("\"", "\"\"", x, fixed = TRUE), "\""))
}

#' Open a bounded local database
#' @keywords internal
.cog_connect <- function() {
  path <- tempfile("cog-", fileext = ".duckdb")
  args <- list(dbdir = path)
  if ("shared_home" %in% names(formals(duckdb::duckdb))) args$shared_home <- FALSE
  con <- DBI::dbConnect(do.call(duckdb::duckdb, args))
  attr(con, "cog_scratch_path") <- path
  DBI::dbExecute(con, "SET threads = 2")
  DBI::dbExecute(con, "SET memory_limit = '1GB'")
  DBI::dbExecute(con, "SET preserve_insertion_order = false")
  return(con)
}

#' Read an installed dictionary
#' @keywords internal
.cog_dictionary <- function(file) {
  path <- system.file("extdata", file, package = "cori.data.cog")
  return(utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE, colClasses = "character",
    na.strings = ""))
}

#' Locate a completed snapshot
#' @keywords internal
.cog_snapshot <- function(data_dir, vintage) {
  if (vintage == "latest")
    vintage <- latest_cog_vintage(data_dir)
  if (!grepl("^[A-Za-z0-9_.-]+$", vintage))
    stop("Invalid vintage name.")
  if (!startsWith(vintage, "vintage_"))
    vintage <- paste0("vintage_", vintage)
  path <- file.path(data_dir, "data_processed", vintage)
  if (!file.exists(file.path(path, "manifest.json")))
    stop("Completed local vintage not found: ", path)
  manifest <- jsonlite::read_json(file.path(path, "manifest.json"))
  if (!identical(manifest$schema_version, 2L))
    stop("This reader requires a Census-source schema 2 vintage; the legacy RWJF snapshot is separate.")
  return(path)
}

#' Normalize historical SAS variable names
#' @keywords internal
.cog_sas_name <- function(x) {
  return(gsub("[^A-Za-z0-9_]", "_", trimws(x)))
}

#' Compile the restricted Appendix C formula syntax
#' @keywords internal
.cog_formula <- function(formula, expressions) {
  if (formula == ".")
    return("NULL::DOUBLE")
  summed <- startsWith(formula, "sum(") && endsWith(formula, ")")
  terms <- if (summed)
    strsplit(substr(formula, 5, nchar(formula) - 1), ",", fixed = TRUE)[[1]]
  else formula
  terms <- gsub("[[:space:]]", "", terms)
  if (any(!grepl("^-?[A-Za-z_][A-Za-z_0-9]*$", terms)))
    stop("Unsupported harmonization formula: ", formula)
  sign <- ifelse(startsWith(terms, "-"), "-", "")
  tokens <- sub("^-", "", terms)
  values <- vapply(tokens, function(token) {
    value <- expressions[[token]]
    if (is.null(value))
      stop("Unresolved formula input: ", token)
    return(value)
  }, character(1))
  if (!summed)
    return(paste0(sign, "(", values, ")"))
  present <- paste0("(", values, ") IS NOT NULL", collapse = " OR ")
  total <- paste0(sign, "coalesce((", values, "), 0)", collapse = " + ")
  return(paste0("CASE WHEN ", present, " THEN ", total, " ELSE NULL END"))
}

#' Apply ordered harmonization rules
#' @keywords internal
.cog_expressions <- function(expressions, rules) {
  for (i in seq_len(nrow(rules))) {
    expressions[[rules$variable[i]]] <- .cog_formula(rules$formula[i], expressions)
  }
  return(expressions)
}

#' Export a query to Parquet
#' @keywords internal
.cog_copy <- function(con, query, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  DBI::dbExecute(con, paste0("COPY (", query, ") TO ", .cog_string(path), " (FORMAT PARQUET, COMPRESSION ZSTD, ROW_GROUP_SIZE 8192)"))
  return(invisible(path))
}

#' Check a source key before joining
#' @keywords internal
.cog_unique <- function(con, table, columns) {
  key <- paste(.cog_name(columns), collapse = ", ")
  n <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM (SELECT ", key, " FROM ", table,
    " GROUP BY ", key, " HAVING count(*) > 1)"))$n
  if (n > 0)
    stop("Duplicate source keys in ", table, "; no rows were deduplicated.")
  return(invisible(TRUE))
}

#' Repair a documented CSV quoting defect without changing the source archive
#' @keywords internal
.cog_repair_csv <- function(path) {
  repairs <- .cog_dictionary("source_repairs.csv")
  repairs <- repairs[repairs$file == basename(path), , drop = FALSE]
  if (!nrow(repairs))
    return(path)
  text <- readLines(path, warn = FALSE)
  for (i in seq_len(nrow(repairs))) {
    matches <- which(grepl(repairs$original[i], text, fixed = TRUE))
    if (length(matches) != 1)
      stop("Expected source repair does not match exactly once: ", basename(path))
    text[matches] <- sub(repairs$original[i], repairs$replacement[i], text[matches], fixed = TRUE)
  }
  temp <- tempfile(fileext = ".csv")
  writeLines(text, temp)
  return(temp)
}


#' Close a package-owned scratch database
#' @keywords internal
.cog_disconnect <- function(con) {
  path <- attr(con, "cog_scratch_path")
  DBI::dbDisconnect(con, shutdown = TRUE)
  if (!is.null(path))
    unlink(c(path, paste0(path, ".wal"), paste0(path, ".tmp")), recursive = TRUE)
  return(invisible(TRUE))
}
