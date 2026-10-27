# Local reconciliation helpers
# Audit outputs are written beneath the package project.

#' Attribute income differences
#' @param project_dir Package project directory.
#' @keywords internal
.cog_attribute_income_differences <- function(project_dir) {
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  path <- .cog_snapshot("data/cog", "census_2026_07_v3")
  variables <- get_cog_codebook(data_dir = "data/cog", vintage = "census_2026_07_v3")$variable
  out <- list()
  for (year in 2012:2024) {
    h <- paste0(path, "/harmonized/year=", year, "/part-0.parquet")
    raw <- paste0(path, "/raw/year=", year, "/items.parquet")
    b <- paste0("validation/willamette/by_indicator_batch/batch_", ceiling(match("Total_Income_Taxes",
      variables)/24), "/year=", year, "/*.parquet")
    key <- if (year <= 2016)
      "left(h.source_id,9)"
    else "right(h.source_id,6)"
    sql <- paste0("SELECT ", year, paste0(
      " AS year, count(*) FILTER(WHERE h.Total_Income_Taxes IS NULL AND ",
      "b.Total_Income_Taxes<>0) missing_nonzero_income, count(*) FILTER(WHERE ",
      "h.Total_Income_Taxes IS NULL AND b.Total_Income_Taxes<>0 AND ",
      "b.Total_Income_Taxes=r.old_sum) explained_by_old_tax_scope FROM ",
      "read_parquet('"
    ),
      h, "',hive_partitioning=false) h JOIN read_parquet('", b, "') b ON ", key, "=b.match_id LEFT JOIN (SELECT source_id,sum(value) old_sum FROM read_parquet('",
      raw, paste0(
        "',hive_partitioning=false) WHERE variable IN ",
        "('T40','T41','T50','T51','T53','T99') GROUP BY source_id) r ",
        "USING(source_id)"
      ))
    out[[length(out) + 1L]] <- DBI::dbGetQuery(con, sql)
  }
  dta <- do.call(rbind, out)
  utils::write.csv(dta, "validation/definition_difference_attribution.csv", row.names = FALSE)
  print(colSums(dta[-1]))
  return(invisible(TRUE))
}

#' Audit missing source inputs
#' @param project_dir Package project directory.
#' @keywords internal
.cog_audit_missing_source_inputs <- function(project_dir) {
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  d <- "validation/final_reconciliation"
  m <- utils::read.csv(file.path(d, "missing_classified.csv"), colClasses = c(source_id = "character",
    match_id = "character", government_type = "character"))
  m <- m[m$classification == "absent_effective_source_inputs", ]
  DBI::dbWriteTable(con, "m", m)
  DBI::dbWriteTable(con, "operands", utils::read.csv(file.path(d, "formula_source_operands.csv")))
  out <- list()
  for (year in sort(unique(m$year))) {
    raw <- paste0("data/cog/data_processed/vintage_census_2026_07_v3/raw/year=", year,
      "/items.parquet")
    q <- paste0(paste0(
      "SELECT ",
      "m.source_id,m.year,m.variable,m.government_name,m.willamette_value,strin",
      "g_agg(o.code,',' ORDER BY o.code) expected_codes,count(r.variable) ",
      "source_item_records,count(r.value) source_reported_values FROM m JOIN ",
      "operands o ON m.variable=o.variable LEFT JOIN read_parquet('"
    ),
      raw, "',hive_partitioning=false) r ON m.source_id=r.source_id AND o.code=r.variable WHERE m.year=",
      year, " GROUP BY ALL")
    out[[length(out) + 1]] <- DBI::dbGetQuery(con, q)
  }
  x <- do.call(rbind, out)
  stopifnot(nrow(x) == nrow(m), all(x$source_reported_values == 0))
  utils::write.csv(x, file.path(d, "absent_source_input_evidence.csv"), row.names = FALSE)
  print(table(x$source_item_records))
  return(invisible(TRUE))
}

#' Classify missing records
#' @param project_dir Package project directory.
#' @keywords internal
.cog_classify_missing_records <- function(project_dir) {
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  p <- .cog_snapshot("data/cog", "census_2026_07_v3")
  d <- "validation/final_reconciliation"
  m <- utils::read.csv(file.path(d, "missing_nonzero.csv"), colClasses = c(source_id = "character",
    match_id = "character", government_type = "character"))
  DBI::dbWriteTable(con, "missing", m)
  old <- utils::read.csv(file.path(p, "harmonization_rules_appendix_c.csv"))
  new <- utils::read.csv(file.path(p, "harmonization_rules.csv"))
  codes <- unique(unlist(regmatches(c(old$formula, new$formula), gregexpr("(?<![A-Za-z_0-9])_?[A-Z0-9]{3}(?![A-Za-z_0-9])",
    c(old$formula, new$formula), perl = TRUE))))
  results <- list()
  for (year in sort(unique(m$year))) {
    raw <- paste0(p, "/raw/year=", year, "/items.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW r AS SELECT * FROM read_parquet('",
      raw, "',hive_partitioning=false)"))
    observed <- DBI::dbGetQuery(con, "SELECT DISTINCT variable FROM r")$variable
    pivot <- paste0("max(value) FILTER(WHERE variable=", .cog_string(observed), ") AS ",
      .cog_name(observed), collapse = ",")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE wide AS SELECT source_id,", pivot,
      " FROM r GROUP BY source_id"))
    inputs <- as.list(ifelse(sub("^_", "", codes) %in% observed, .cog_name(sub("^_", "",
      codes)), "NULL::DOUBLE"))
    names(inputs) <- codes
    a <- .cog_expressions(.cog_expressions(inputs, old[old$stage == "modern", ]), old[old$stage ==
      "common", ])
    b <- .cog_expressions(.cog_expressions(inputs, new[new$stage == "modern", ]), new[new$stage ==
      "common", ])
    for (v in unique(m$variable[m$year == year])) {
      sql <- paste0("SELECT m.*,", a[[v]], " AS appendix_value,", b[[v]], " AS effective_before_type_filter FROM missing m JOIN wide w USING(source_id) WHERE m.year=",
        year, " AND m.variable=", .cog_string(v))
      x <- DBI::dbGetQuery(con, sql)
      x$classification <- ifelse(!is.na(x$appendix_value) & x$appendix_value == x$willamette_value,
        "documented_formula_difference", "absent_effective_source_inputs")
      if (v == "Elem_Educ_IG_Sch_to_Sch")
        x$classification[x$government_type != "5" & !is.na(x$effective_before_type_filter) &
         x$effective_before_type_filter == x$willamette_value] <- "non_school_payer_excluded"
      if (b[[v]] == "NULL::DOUBLE")
        x$classification <- "no_annual_definition"
      unexpected <- !is.na(x$effective_before_type_filter) & !(v == "Elem_Educ_IG_Sch_to_Sch" &
        x$government_type != "5")
      if (any(unexpected))
        stop("Unexpected missing harmonized value: ", year, " ", v)
      results[[length(results) + 1]] <- x
    }
    message(year)
  }
  x <- do.call(rbind, results)
  utils::write.csv(x, file.path(d, "missing_classified.csv"), row.names = FALSE)
  print(table(x$classification))
  return(invisible(TRUE))
}

#' Explain differences
#' @param project_dir Package project directory.
#' @keywords internal
.cog_explain_differences <- function(project_dir) {
  # Compare ----
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  path <- .cog_snapshot(here::here("data", "cog"), "latest")
  variables <- get_cog_codebook(data_dir = "data/cog", vintage = "census_2026_07_v3")$variable
  selected <- c("Total_Income_Taxes", "Individual_Income_Tax", "Fed_IGR_Gen_Support", "Elem_Educ_IG_Local_Govts",
    "Elem_Educ_IG_Sch_to_Sch", "Misc_General_Rev_NEC", "Health_Total_Expend", "General_Expenditure",
    "Total_Expenditure", "IG_Exp_To_Local_Govts")
  results <- list()
  for (year in c(1977, 2008, 2012, 2013, 2024)) {
    h <- file.path(path, "harmonized", paste0("year=", year), "part-0.parquet")
    for (variable in selected) {
      b <- here::here("validation", "willamette", "by_indicator_batch", paste0("batch_",
        ceiling(match(variable, variables)/24)), paste0("year=", year), "*.parquet")
      key <- if (year <= 2016)
        "left(h.source_id,9)"
      else "right(h.source_id,6)"
      sql <- paste0("SELECT h.source_id, h.government_name, h.", variable, " census_derived, b.",
        variable, " willamette, h.source_file FROM read_parquet('", h, "',hive_partitioning=false) h JOIN read_parquet('",
        b, "') b ON ", key, "=b.match_id WHERE h.", variable, " <> b.", variable, " ORDER BY abs(h.",
        variable, "-b.", variable, ") DESC, h.source_id LIMIT 5")
      dta <- DBI::dbGetQuery(con, sql)
      if (nrow(dta)) {
        dta$year <- year
        dta$variable <- variable
        dta$interpretation <- "Benchmark difference; consult Census alignment documentation before assigning a cause."
        results[[length(results) + 1L]] <- dta
      }
    }
  }
  utils::write.csv(do.call(rbind, results), here::here("validation", "difference_examples.csv"),
    row.names = FALSE)
  return(invisible(TRUE))
}

#' Reconcile missing records
#' @param project_dir Package project directory.
#' @keywords internal
.cog_reconcile_missing_records <- function(project_dir) {
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  p <- .cog_snapshot("data/cog", "census_2026_07_v3")
  benchmark_manifest <- jsonlite::read_json("validation/willamette/manifest.json")
  stopifnot(benchmark_manifest$census_vintage == basename(p), identical(benchmark_manifest$md5,
    readLines("validation/willamette/willamette.md5", n = 1)))
  dir.create("validation/final_reconciliation", showWarnings = FALSE)
  DBI::dbExecute(con, paste0(
    "CREATE TABLE bfull AS SELECT ",
    "GOVSid,FIPSid,Year4,State_Code,Type_Code,County,Name,FIPS_Code_State,FIP",
    "S_County,FIPS_Place,FIPS_Combined,FYEndDate,YearPop,SchLevCode,Populatio",
    "n,FunctionCode,Enrollment,year,match_id FROM ",
    "read_parquet('validation/willamette/willamette.parquet')"
  ))
  meta <- setdiff(DBI::dbListFields(con, "bfull"), get_cog_codebook(data_dir = "data/cog", vintage = "census_2026_07_v3")$variable)
  print(meta)
  missing <- list()
  unmatched <- list()
  for (year in get_cog_coverage(vintage = "census_2026_07_v3")$year) {
    h <- paste0(p, "/harmonized/year=", year, "/part-0.parquet")
    key <- if (year <= 2016)
      "left(source_id,9)"
    else "right(source_id,6)"
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW h AS SELECT *, ", key, " match_id FROM read_parquet('",
      h, "',hive_partitioning=false)"))
    bmeta <- DBI::dbGetQuery(con, paste0("SELECT ", paste(.cog_name(meta), collapse = ","),
      " FROM bfull WHERE year=", year, " AND (match_id IS NULL OR match_id NOT IN (SELECT match_id FROM h))"))
    if (nrow(bmeta)) {
      bmeta$side = "willamette_only"
      unmatched[[length(unmatched) + 1]] <- bmeta
    }
    cmeta <- DBI::dbGetQuery(con, paste0(paste0(
      "SELECT source_id,match_id,government_name,government_type,year FROM h ",
      "WHERE match_id NOT IN (SELECT match_id FROM bfull WHERE year="
    ),
      year, " AND match_id IS NOT NULL)"))
    if (nrow(cmeta))
      utils::write.csv(cmeta, paste0("validation/final_reconciliation/census_only_",
        year, ".csv"), row.names = FALSE)
    counts <- utils::read.csv(paste0("validation/willamette/comparison_", year, ".csv"))
    vars <- counts$variable[counts$census_missing_willamette_nonzero > 0]
    for (variable in vars) {
      batch <- ceiling(match(variable, get_cog_codebook(data_dir = "data/cog", vintage = "census_2026_07_v3")$variable)/24)
      b <- paste0("validation/willamette/by_indicator_batch/batch_", batch, "/year=",
        year, "/*.parquet")
      sql <- paste0("SELECT h.source_id,h.match_id,h.government_name,h.government_type,",
        year, " AS year, '", variable, "' AS variable, b.", variable, " willamette_value FROM h JOIN read_parquet('",
        b, "') b USING(match_id) WHERE h.", variable, " IS NULL AND b.", variable,
        "<>0")
      missing[[length(missing) + 1]] <- DBI::dbGetQuery(con, sql)
    }
    message(year)
  }
  utils::write.csv(do.call(rbind, unmatched), "validation/final_reconciliation/willamette_only.csv",
    row.names = FALSE)
  utils::write.csv(do.call(rbind, missing), "validation/final_reconciliation/missing_nonzero.csv",
    row.names = FALSE)
  return(invisible(TRUE))
}

#' Reconcile unmatched records
#' @param project_dir Package project directory.
#' @keywords internal
.cog_reconcile_unmatched_records <- function(project_dir) {
  # Candidate names are scoped by Census state, county and government type.
  # Preserve exact official identifier evidence for every unmatched record.
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  d <- "validation/final_reconciliation"
  DBI::dbExecute(con, paste0(
    "CREATE TABLE b AS SELECT ",
    "year,match_id,GOVSid,FIPSid,Name,Type_Code,State_Code,County FROM ",
    "read_parquet('validation/willamette/willamette.parquet') WHERE ",
    "year<=2016"
  ))
  DBI::dbExecute(con, paste0(
    "CREATE TABLE c AS SELECT year,source_id,left(source_id,9) ",
    "match_id,government_name,government_type FROM ",
    "read_parquet('data/cog/data_processed/vintage_census_2026_07_v3/harmoniz",
    "ed/year=*/*.parquet',hive_partitioning=true) WHERE year<=2016"
  ))
  x <- readLines("data/sources/census-crosswalk/extracted/PID_GID_Crosswalk.txt", warn = FALSE,
    encoding = "latin1")
  DBI::dbWriteTable(con, "crosswalk", data.frame(pid = substr(x, 1, 6), gid = substr(x, 8,
    21), gid9 = substr(x, 8, 16), name = trimws(substr(x, 23, nchar(x)))))
  DBI::dbExecute(con, "CREATE TABLE bu AS SELECT b.* FROM b ANTI JOIN c USING(year,match_id)")
  DBI::dbExecute(con, "CREATE TABLE cu AS SELECT c.* FROM c ANTI JOIN b USING(year,match_id)")
  namejoin <- "upper(trim(b.Name))=upper(trim(c.government_name)) AND lpad(b.State_Code,2,'0')=left(c.match_id,2) AND lpad(b.County,3,'0')=substr(c.match_id,4,3) AND b.Type_Code=c.government_type AND b.year=c.year AND upper(trim(b.Name)) NOT IN ('NOT AVAILABLE','UNKNOWN','N/A','NA','')"
  q <- paste0(paste0(
    "SELECT b.year,b.match_id AS willamette_id,b.Name,c.source_id AS ",
    "census_id,c.government_name FROM bu b JOIN c ON "
  ),
    namejoin)
  utils::write.csv(DBI::dbGetQuery(con, q), file.path(d, "willamette_name_candidates.csv"),
    row.names = FALSE)
  q <- paste0(paste0(
    "SELECT c.year,c.source_id AS census_id,c.government_name,b.match_id AS ",
    "willamette_id,b.Name FROM cu c JOIN b ON "
  ),
    namejoin)
  utils::write.csv(DBI::dbGetQuery(con, q), file.path(d, "census_name_candidates.csv"), row.names = FALSE)
  q <- paste0(
    "SELECT b.year,b.match_id AS willamette_id,b.Name,right(b.FIPSid,6) AS ",
    "willamette_pid,x.gid AS official_gid,c.source_id AS ",
    "census_id,c.government_name FROM bu b LEFT JOIN crosswalk x ON ",
    "right(b.FIPSid,6)=x.pid LEFT JOIN c ON c.year=b.year AND ",
    "c.match_id=x.gid9"
  )
  utils::write.csv(DBI::dbGetQuery(con, q), file.path(d, "willamette_crosswalk_candidates.csv"),
    row.names = FALSE)
  utils::write.csv(DBI::dbGetQuery(con, paste0(
    "SELECT cu.*, x.pid, x.gid, x.name AS crosswalk_name FROM cu LEFT JOIN ",
    "crosswalk x ON cu.match_id=x.gid9"
  )),
    file.path(d, "census_crosswalk_evidence.csv"), row.names = FALSE)
  print(DBI::dbGetQuery(con, "SELECT count(*) FROM bu"))
  print(DBI::dbGetQuery(con, "SELECT count(*) FROM cu"))
  return(invisible(TRUE))
}

#' Refine missing records
#' @param project_dir Package project directory.
#' @keywords internal
.cog_refine_missing_records <- function(project_dir) {
  previous_dir <- setwd(project_dir)
  on.exit(setwd(previous_dir), add = TRUE)
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  d <- "validation/final_reconciliation"
  m <- utils::read.csv(file.path(d, "missing_classified.csv"), colClasses = c(source_id = "character",
    match_id = "character", government_type = "character"))
  m$classification[m$variable == "Elem_Educ_IG_Sch_to_Sch" & m$government_type != "5" & m$classification ==
    "absent_effective_source_inputs"] <- "non_school_payer_excluded_amount_not_reproduced"
  DBI::dbWriteTable(con, "m", m)
  x <- DBI::dbGetQuery(con, paste0(
    "SELECT ",
    "m.source_id,m.year,b.Individual_Income_Tax,b.Corp_Net_Income_Tax,b.Death",
    "_and_Gift_Tax,b.Docum_and_Stock_Tr_Tax,b.Severance_Tax,b.Taxes_NEC FROM ",
    "m JOIN read_parquet('validation/willamette/willamette.parquet') b ",
    "USING(year,match_id) WHERE m.variable='Total_Income_Taxes' AND ",
    "m.classification='absent_effective_source_inputs'"
  ))
  x$benchmark_income_components <- rowSums(x[c("Individual_Income_Tax", "Corp_Net_Income_Tax")],
    na.rm = TRUE)
  x$benchmark_other_taxes <- rowSums(x[c("Death_and_Gift_Tax", "Docum_and_Stock_Tr_Tax",
    "Severance_Tax", "Taxes_NEC")], na.rm = TRUE)
  utils::write.csv(x, file.path(d, "income_remaining_components.csv"), row.names = FALSE)
  for (year in 2012:2024) {
    raw <- paste0("data/cog/data_processed/vintage_census_2026_07_v3/raw/year=", year,
      "/items.parquet")
    q <- paste0("SELECT m.source_id,m.year,m.variable,sum(r.value) utility_transfers FROM m JOIN read_parquet('",
      raw, "',hive_partitioning=false) r USING(source_id) WHERE m.year=", year, " AND m.variable IN ('General_Expenditure','General_Current_Expend') AND r.variable IN ('L91','L92','L93','L94','M91','M92','M93','M94') GROUP BY m.source_id,m.year,m.variable")
    z <- DBI::dbGetQuery(con, q)
    idx <- match(paste(z$source_id, z$year, z$variable), paste(m$source_id, m$year, m$variable))
    good <- !is.na(idx) & z$utility_transfers == m$willamette_value[idx]
    m$classification[idx[good]] <- "utility_transfers_excluded_from_general_sector"
  }
  idx <- match(paste(x$source_id, x$year), paste(m$source_id[m$variable == "Total_Income_Taxes"],
    m$year[m$variable == "Total_Income_Taxes"]))
  rows <- which(m$variable == "Total_Income_Taxes")[idx]
  good <- x$benchmark_income_components == 0 & x$benchmark_other_taxes == m$willamette_value[rows]
  m$classification[rows[good]] <- "benchmark_other_taxes_only_with_source_amount_difference"
  utils::write.csv(m, file.path(d, "missing_classified.csv"), row.names = FALSE)
  print(table(m$classification))
  print(table(x$benchmark_income_components > 0))
  return(invisible(TRUE))
}
