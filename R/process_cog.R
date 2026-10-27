# Census finance source processing
# Historical tables and current item records retain their native layouts.

#' Read a Census government directory
#' @keywords internal
.cog_directory <- function(path, year) {
  text <- readLines(path, warn = FALSE)
  old <- year < 2017
  width <- if (old)
    14L
  else 12L
  if (any(nchar(text) != if (old) 153L else 146L))
    stop("Unexpected directory width: ", path)
  id <- substr(text, 1, width)
  valid_id <- grepl(paste0("^[0-9]{", width, "}$"), id)
  county <- if (old)
    paste0(substr(text, 114, 115), substr(text, 116, 118))
  else substr(id, 1, 6)
  if (!old)
    county <- paste0(substr(id, 1, 2), substr(id, 4, 6))
  type <- ifelse(valid_id, substr(id, 3, 3), NA_character_)
  valid <- valid_id & type %in% as.character(1:5) & grepl("^[0-9]{5}$", county) & !substr(county,
    3, 5) %in% c("000", "999")
  county[!valid] <- NA_character_
  dta <- data.frame(source_id = id, government_id = paste0(if (old)
    "gid:"
  else "pid:", if (old)
    id
  else substr(id, 7, 12)), government_type = type, government_name = trimws(substr(text,
    width + 1, width + 64)), geoid = county, geoid_basis = ifelse(is.na(county), "unassigned",
    "source_directory"), geoid_reference_year = as.integer(year), source_row = seq_along(text),
    source_text = text, stringsAsFactors = FALSE)
  dta$directory_status <- ifelse(valid_id, "parsed", "invalid_identifier")
  dta$government_name[!valid_id] <- NA_character_
  dta$government_id[!valid_id] <- NA_character_
  if (anyDuplicated(id))
    stop("Duplicate directory IDs: ", path)
  return(dta)
}

#' Build a conservative historical geography reference
#' @keywords internal
.cog_reference <- function(source_dir, files) {
  rows <- files[files$layout == "gid" & as.integer(files$year) >= 2013L, ]
  refs <- lapply(seq_len(nrow(rows)), function(i) {
    dta <- .cog_directory(file.path(source_dir, rows$directory[i]), as.integer(rows$year[i]))
    dta$legacy_id <- substr(dta$source_id, 1, 9)
    return(dta[, c("legacy_id", "geoid", "geoid_reference_year")])
  })
  dta <- do.call(rbind, refs)
  return(dta)
}

#' Read a fixed-width Census item file without dropping source fields
#' @keywords internal
.cog_items <- function(con, path, year) {
  width <- if (year < 2017)
    14L
  else 12L
  read_sql <- paste0("read_csv(", .cog_string(path), ", header=false, columns={'source_text':'VARCHAR'}, delim='\\t', quote='', escape='', parallel=false)")
  DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE lines AS SELECT row_number() OVER () source_row, * FROM ",
    read_sql))
  invalid <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM lines WHERE length(source_text) NOT IN (",
    width + 20, ",", width + 21, ") OR NOT regexp_full_match(substr(source_text,1,", width,
    "), '[0-9]{", width, "}') OR NOT regexp_full_match(substr(source_text,", width + 1,
    ",3), '[A-Z0-9]{3}') OR try_cast(substr(source_text,", width + 16, ",4) AS INTEGER) IS DISTINCT FROM ",
    year, " OR (trim(substr(source_text,", width + 4, ",12)) <> '' AND try_cast(substr(source_text,",
    width + 4, ",12) AS DOUBLE) IS NULL)"))$n
  if (invalid > 0)
    stop("Invalid Census item lines: ", invalid, " in ", path)
  DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE items AS SELECT source_row, source_text, substr(source_text,1,",
    width, ") source_id, substr(source_text,", width + 1, ",3) AS variable, cast(nullif(trim(substr(source_text,",
    width + 4, ",12)), '') AS DOUBLE) AS value, ", year, "::INTEGER AS year, substr(source_text,",
    width + 20, ") flag FROM lines"))
  .cog_unique(con, "items", c("source_id", "variable"))
  DBI::dbExecute(con, "DROP TABLE lines")
  return(invisible(TRUE))
}

#' Build a year from the Census historical archive
#' @keywords internal
.cog_historical <- function(con, row, source_dir, out, reference, variables, rules) {
  year <- as.integer(row$year)
  fields <- character()
  for (part in c("a", "b", "c")) {
    path <- file.path(source_dir, row[[paste0("finance_", part)]])
    original_path <- path
    path <- .cog_repair_csv(path)
    header <- names(utils::read.csv(text = readLines(path, n = 1, warn = FALSE), nrows = 0,
      check.names = FALSE))
    schema <- paste0(.cog_string(header), ":'VARCHAR'", collapse = ",")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE ", part, " AS SELECT row_number() OVER () source_row, * FROM read_csv(",
      .cog_string(path), ", header=true, strict_mode=false, auto_detect=false, columns={",
      schema, "}, parallel=false, delim=',', quote='\"', escape='\"', nullstr=['',' '])"))
    if (path != original_path)
      unlink(path)
    .cog_unique(con, part, "ID")
    bad <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM ", part, " WHERE try_cast(Year4 AS INTEGER) IS DISTINCT FROM ",
      year, " OR ID IS NULL OR NOT regexp_full_match(ID, '[0-9]{9}')"))$n
    if (bad > 0)
      stop("Invalid historical keys in ", path)
    if (part != "a") {
      mismatch <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM a FULL JOIN ",
        part, " USING(ID) WHERE a.ID IS NULL OR ", part, ".ID IS NULL"))$n
      if (mismatch > 0)
        stop("Historical file key sets disagree: ", year)
    }
    cols <- DBI::dbListFields(con, part)
    fields <- c(fields, cols[!cols %in% c("source_row", if (part != "a") c("SortCode",
      "Year4", "ID"))])
    .cog_copy(con, paste("SELECT * FROM", part), file.path(out, "native", paste0("year=",
      year), paste0(part, ".parquet")))
    numeric_fields <- cols[.cog_sas_name(cols) %in% variables$variable]
    typed <- ifelse(cols %in% numeric_fields, paste0("cast(", .cog_name(cols), " AS DOUBLE) AS ",
      .cog_name(cols)), .cog_name(cols))
    DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE ", part, " AS SELECT ", paste(typed,
      collapse = ","), " FROM ", part))
    DBI::dbExecute(con, "CHECKPOINT")
  }
  join_select <- paste0(
    "SELECT a.*, b.* EXCLUDE(source_row, SortCode, Year4, ID), c.* ",
    "EXCLUDE(source_row, SortCode, Year4, ID)"
  )
  DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE joined AS ", join_select, " FROM a JOIN b USING(ID) JOIN c USING(ID) WHERE FALSE"))
  for (bucket in 0:15) {
    pieces <- paste0("(SELECT * FROM ", c("a", "b", "c"), " WHERE hash(ID) % 16 = ", bucket,
      ") ", c("a", "b", "c"))
    DBI::dbExecute(con, paste0("INSERT INTO joined ", join_select, " FROM ", pieces[1],
      " JOIN ", pieces[2], " USING(ID) JOIN ", pieces[3], " USING(ID)"))
  }
  .cog_copy(con, "SELECT * FROM joined", file.path(out, "raw", paste0("year=", year), "wide.parquet"))
  financial <- fields[.cog_sas_name(fields) %in% variables$variable]
  if (length(financial) != 529L || anyDuplicated(.cog_sas_name(financial)))
    stop("Historical dictionary mismatch: ", year)
  expressions <- as.list(.cog_name(financial))
  names(expressions) <- .cog_sas_name(financial)
  expressions <- .cog_expressions(expressions, rules[rules$stage == "common", ])
  select <- paste0(unlist(expressions[variables$variable]), " AS ", .cog_name(variables$variable),
    collapse = ", ")
  metadata <- paste0("j.ID source_id, 'gid9:' || j.ID government_id, j.\"Type Code\" government_type, j.Name government_name, ",
    paste0(
      "r.geoid, CASE WHEN r.geoid IS NULL THEN 'unassigned' ELSE ",
      "'later_directory_reference' END geoid_basis, "
    ),
    "r.geoid_reference_year, ", year, "::INTEGER AS year, j.source_row, ", .cog_string(basename(row$finance_a)),
    " source_file")
  DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE harmonized AS SELECT ", metadata, ", ",
    select, " FROM joined j LEFT JOIN historical_reference r ON j.ID = r.legacy_id"))
  .cog_copy(con, "SELECT * EXCLUDE(source_text) FROM (SELECT h.*, NULL::VARCHAR source_text FROM harmonized h)",
    file.path(out, "harmonized", paste0("year=", year), "part-0.parquet"))
  meta_names <- c("source_id", "government_id", "government_type", "government_name", "geoid",
    "geoid_basis", "geoid_reference_year", "year", "source_row", "source_file")
  .cog_copy(con, paste0("SELECT ", paste(.cog_name(meta_names), collapse = ", "), " FROM harmonized"),
    file.path(out, "directory", paste0("year=", year), "part-0.parquet"))
  n <- DBI::dbGetQuery(con, "SELECT count(*) n FROM joined")$n
  for (table in c("a", "b", "c", "joined", "harmonized")) DBI::dbExecute(con, paste("DROP TABLE",
    table))
  return(data.frame(year = year, layout = "historical", entities = as.numeric(n), source_records = as.numeric(n),
    indicators = length(financial)))
}

#' Build a year from Census item records
#' @keywords internal
.cog_modern <- function(con, row, source_dir, out, variables, rules) {
  year <- as.integer(row$year)
  directory <- .cog_directory(file.path(source_dir, row$directory), year)
  directory$year <- year
  directory$source_file <- basename(row$directory)
  DBI::dbWriteTable(con, "directory", directory, overwrite = TRUE)
  .cog_copy(con, "SELECT * FROM directory", file.path(out, "directory", paste0("year=", year),
    "part-0.parquet"))
  .cog_items(con, file.path(source_dir, row$finance_a), year)
  .cog_copy(con, "SELECT * FROM items", file.path(out, "raw", paste0("year=", year), "items.parquet"))
  codes <- DBI::dbGetQuery(con, "SELECT DISTINCT variable FROM items ORDER BY variable")$variable
  .cog_copy(con, "SELECT variable, count(*) n_records, count(value) n_reported FROM items GROUP BY variable",
    file.path(out, "coverage", paste0("year=", year), "items.parquet"))
  inputs <- unique(unlist(regmatches(rules$formula[rules$stage == "modern"], gregexpr("(?<![A-Za-z_0-9])_?[A-Z0-9]{3}(?![A-Za-z_0-9])",
    rules$formula[rules$stage == "modern"], perl = TRUE))))
  source_codes <- sub("^_", "", inputs)
  pivot <- paste0("max(value) FILTER(WHERE variable = ", .cog_string(codes), ") AS ", .cog_name(codes),
    collapse = ", ")
  DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE wide AS SELECT source_id, ", pivot,
    " FROM items GROUP BY source_id"))
  expressions <- as.list(ifelse(source_codes %in% codes, .cog_name(source_codes), "NULL::DOUBLE"))
  names(expressions) <- inputs
  expressions <- .cog_expressions(expressions, rules[rules$stage == "modern", ])
  expressions$Elem_Educ_IG_Sch_to_Sch <- paste0("CASE WHEN substr(w.source_id,3,1) = '5' THEN ",
    expressions$Elem_Educ_IG_Sch_to_Sch, " ELSE NULL::DOUBLE END")
  expressions <- .cog_expressions(expressions, rules[rules$stage == "common", ])
  select <- paste0(unlist(expressions[variables$variable]), " AS ", .cog_name(variables$variable),
    collapse = ", ")
  missing_id <- if (year < 2017)
    "'gid:' || w.source_id"
  else "'pid:' || substr(w.source_id,7,6)"
  metadata <- paste0("w.source_id, coalesce(d.government_id, ", missing_id, ") government_id, coalesce(d.government_type, substr(w.source_id,3,1)) government_type, d.government_name, ",
    if (year < 2017)
      "d.geoid, coalesce(d.geoid_basis,'missing_directory') geoid_basis, d.geoid_reference_year, "
    else paste0(paste0(
      "CASE WHEN substr(w.source_id,3,1) IN ('1','2','3','4','5') AND ",
      "substr(w.source_id,4,3) NOT IN ('000','999') THEN ",
      "substr(w.source_id,1,2)||substr(w.source_id,4,3) END geoid, "
    ),
      paste0(
        "CASE WHEN substr(w.source_id,3,1) IN ('1','2','3','4','5') AND ",
        "substr(w.source_id,4,3) NOT IN ('000','999') THEN 'source_identifier' ",
        "ELSE 'unassigned' END geoid_basis, "
      ),
      year, " AS geoid_reference_year, "), year, "::INTEGER AS year, NULL::BIGINT source_row, ",
    .cog_string(basename(row$finance_a)), " source_file")
  .cog_copy(con, paste0("SELECT ", metadata, ", ", select, " FROM wide w LEFT JOIN directory d USING(source_id)"),
    file.path(out, "harmonized", paste0("year=", year), "part-0.parquet"))
  n <- DBI::dbGetQuery(con, "SELECT count(*) n FROM wide")$n
  count <- DBI::dbGetQuery(con, "SELECT count(*) n FROM items")$n
  for (table in c("items", "wide", "directory")) DBI::dbExecute(con, paste("DROP TABLE",
    table))
  return(data.frame(year = year, layout = row$layout, entities = as.numeric(n), source_records = as.numeric(count),
    indicators = length(codes)))
}

#' Build a local Census finance vintage
#'
#' Processes every source year and all 576 harmonized financial indicators.
#' Raw Census fields and item flags are retained. Willamette data is not a
#' production input. A failed build never changes the latest-vintage pointer.
#'
#' @param source_dir Directory populated by [download_cog()].
#' @param data_dir Local COG data root.
#' @param vintage New release name. Existing releases are never overwritten.
#' @param years Years to build; `NULL` builds the entire pinned release.
#' @param resume Resume an incomplete build with unchanged source files and rules.
#'   Do not resume after changing financial processing code.
#' @return The completed vintage directory, invisibly.
#' @export
#' @examples
#' \dontrun{build_cog_local(vintage = "census_2026_07")}
build_cog_local <- function(source_dir = "data/sources", data_dir = "data/cog", vintage = "census_2026_07",
  years = NULL, resume = FALSE) {
  if (!grepl("^[A-Za-z0-9_.-]+$", vintage))
    stop("Invalid vintage name.")
  tag <- if (startsWith(vintage, "vintage_"))
    vintage
  else paste0("vintage_", vintage)
  parent <- file.path(data_dir, "data_processed")
  out <- file.path(parent, paste0(tag, ".building"))
  final <- file.path(parent, tag)
  if ((!resume && dir.exists(out)) || dir.exists(final))
    stop("Build directory already exists; choose a new vintage: ", tag)
  files <- .cog_dictionary("source_files.csv")
  if (!is.null(years)) {
    if (any(!years %in% files$year))
      stop("Years outside the pinned source release.")
    selected <- files[files$year %in% years, ]
  }
  else selected <- files
  required <- unique(stats::na.omit(unlist(selected[c("finance_a", "finance_b", "finance_c",
    "directory")])))
  required <- unique(c(required, files$directory[files$layout == "gid"]))
  if (any(!file.exists(file.path(source_dir, required))))
    stop("Missing Census source files. Run download_cog() first.")
  variables <- .cog_dictionary("harmonized_variables.csv")
  rules <- .cog_dictionary("harmonization_rules.csv")
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  reference <- .cog_reference(source_dir, files)
  DBI::dbWriteTable(con, "reference_candidates", reference)
  DBI::dbExecute(con, paste0(
    "CREATE TABLE historical_reference AS SELECT legacy_id, CASE WHEN ",
    "count(DISTINCT geoid)=1 THEN min(geoid) END geoid, CASE WHEN ",
    "count(DISTINCT geoid)=1 THEN min(geoid_reference_year) FILTER(WHERE ",
    "geoid IS NOT NULL) END geoid_reference_year FROM reference_candidates ",
    "GROUP BY legacy_id"
  ))
  if (resume && dir.exists(out)) {
    previous <- utils::read.csv(file.path(out, "source_checksums.csv"), stringsAsFactors = FALSE)
    current_hashes <- unname(tools::md5sum(file.path(source_dir, previous$path)))
    if (!identical(previous$md5, current_hashes) || !setequal(previous$path, required))
      stop("Source inputs changed; start a new build.")
    rule_path <- system.file("extdata", "harmonization_rules.csv", package = "cori.data.cog")
    if (unname(tools::md5sum(rule_path)) != unname(tools::md5sum(file.path(out, "harmonization_rules.csv"))))
      stop("Harmonization rules changed; start a new build.")
  }
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  for (file in c("source_files.csv", "source_archives.csv", "harmonized_variables.csv", "raw_variables.csv",
    "harmonization_rules.csv", "source_repairs.csv", "formula_audit.csv", "harmonization_rules_appendix_c.csv")) {
    file.copy(system.file("extdata", file, package = "cori.data.cog"), file.path(out, file))
  }
  .cog_copy(con, "SELECT * FROM reference_candidates", file.path(out, "geography_reference.parquet"))
  source_manifest <- data.frame(path = required, md5 = unname(tools::md5sum(file.path(source_dir,
    required))))
  utils::write.csv(source_manifest, file.path(out, "source_checksums.csv"), row.names = FALSE)
  counts <- list()
  coverage_file <- file.path(out, "coverage.csv")
  completed <- if (resume && file.exists(coverage_file))
    utils::read.csv(coverage_file, stringsAsFactors = FALSE)
  else data.frame()
  for (i in seq_len(nrow(selected))) {
    row <- selected[i, ]
    if (nrow(completed) && row$year %in% completed$year) {
      counts[[i]] <- completed[completed$year == row$year, , drop = FALSE]
      next
    }
    if (resume) {
      for (folder in c("native", "raw", "harmonized", "directory", "coverage")) {
        unlink(file.path(out, folder, paste0("year=", row$year)), recursive = TRUE)
      }
    }
    message("Building Census finance ", row$year)
    counts[[i]] <- if (row$layout == "historical") {
      .cog_historical(con, row, source_dir, out, reference, variables, rules)
    }
    else .cog_modern(con, row, source_dir, out, variables, rules)
    utils::write.csv(do.call(rbind, counts), file.path(out, "coverage.csv"), row.names = FALSE)
  }
  coverage <- do.call(rbind, counts)
  .cog_refresh_geography(con, out, coverage$year[coverage$layout == "historical"])
  jsonlite::write_json(list(schema_version = 2L, vintage = tag, created_utc = format(Sys.time(),
    tz = "UTC", usetz = TRUE), years = as.integer(selected$year), financial_variables = nrow(variables),
    entities = sum(coverage$entities), source = "US Census Bureau", harmonization = "Willamette definitions with audited formula corrections",
    unit = "thousands of nominal dollars", complete_pinned_release = nrow(selected) ==
      nrow(files)), file.path(out, "manifest.json"), pretty = TRUE, auto_unbox = TRUE)
  checks <- .cog_validate_path(out)
  utils::write.csv(checks, file.path(out, "validation.csv"), row.names = FALSE)
  if (!all(checks$passed))
    stop("Snapshot validation failed. Latest pointer is unchanged.")
  if (!file.rename(out, final))
    stop("Could not finalize local snapshot.")
  pointer <- tempfile("latest-", tmpdir = parent)
  writeLines(tag, pointer)
  if (!file.rename(pointer, file.path(parent, "_LATEST")))
    stop("Could not update latest pointer.")
  return(invisible(final))
}

#' Apply the audited reference year to historical metadata
#' @keywords internal
.cog_refresh_geography <- function(con, path, years) {
  for (year in years) {
    for (layer in c("harmonized", "directory")) {
      file <- file.path(path, layer, paste0("year=", year), "part-0.parquet")
      query <- paste0("SELECT h.* REPLACE(r.geoid AS geoid, r.geoid_reference_year AS geoid_reference_year, ",
        "CASE WHEN r.geoid IS NULL THEN 'unassigned' ELSE 'later_directory_reference' END AS geoid_basis) ",
        "FROM read_parquet(", .cog_string(file), ", hive_partitioning=false) h LEFT JOIN historical_reference r ON h.source_id=r.legacy_id")
      mismatch <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM read_parquet(",
        .cog_string(file), ", hive_partitioning=false) h LEFT JOIN historical_reference r ON h.source_id=r.legacy_id WHERE ",
        "h.geoid IS DISTINCT FROM r.geoid OR h.geoid_reference_year IS DISTINCT FROM r.geoid_reference_year"))$n
      if (mismatch > 0) {
        temp <- paste0(file, ".tmp")
        .cog_copy(con, query, temp)
        if (!file.rename(temp, file))
         stop("Could not update historical geography metadata.")
      }
    }
  }
  return(invisible(TRUE))
}
