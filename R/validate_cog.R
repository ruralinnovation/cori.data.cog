#' Validate a local Census finance vintage
#' @inheritParams read_cog
#' @return A data frame of checks with a logical passed column.
#' @export
validate_cog_snapshot <- function(data_dir = "data/cog", vintage = "latest") {
  return(.cog_validate_path(.cog_snapshot(data_dir, vintage)))
}

#' Validate source retention and the harmonized schema
#' @keywords internal
.cog_validate_path <- function(path) {
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  coverage <- utils::read.csv(file.path(path, "coverage.csv"))
  variables <- utils::read.csv(file.path(path, "harmonized_variables.csv"), stringsAsFactors = FALSE)$variable
  raw_variables <- utils::read.csv(file.path(path, "raw_variables.csv"), stringsAsFactors = FALSE)$variable
  checks <- list()
  for (i in seq_len(nrow(coverage))) {
    year <- coverage$year[i]
    historical <- coverage$layout[i] == "historical"
    file <- file.path(path, "harmonized", paste0("year=", year), "part-0.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW h AS SELECT * FROM read_parquet(",
      .cog_string(file), ", hive_partitioning=false)"))
    columns <- DBI::dbListFields(con, "h")
    counts <- DBI::dbGetQuery(con, paste0(
      "SELECT count(*) n, count(DISTINCT source_id) ids, count(*) FILTER(WHERE ",
      "source_id IS NULL OR year IS NULL) missing_keys FROM h"
    ))
    rawfile <- file.path(path, "raw", paste0("year=", year), if (historical)
      "wide.parquet"
    else "items.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW r AS SELECT * FROM read_parquet(",
      .cog_string(rawfile), ", hive_partitioning=false)"))
    rawcounts <- DBI::dbGetQuery(con, "SELECT count(*) n FROM r")$n
    key <- if (historical)
      "ID"
    else "source_id"
    mismatch <- DBI::dbGetQuery(con, paste0("SELECT count(*) n FROM (SELECT DISTINCT ",
      key, " id FROM r) r FULL JOIN h ON r.id = h.source_id WHERE r.id IS NULL OR h.source_id IS NULL"))$n
    known <- if (historical)
      TRUE
    else all(DBI::dbGetQuery(con, "SELECT DISTINCT variable FROM r")$variable %in% raw_variables)
    checks[[i]] <- data.frame(year = year, check = c("all_576_indicators", "unique_entity_keys",
      "entity_count", "raw_record_count", "raw_entity_retention", "all_item_codes_documented"),
      passed = c(length(variables) == 576 && all(variables %in% columns), counts$n ==
        counts$ids && counts$missing_keys == 0, counts$n == coverage$entities[i], rawcounts ==
        coverage$source_records[i], mismatch == 0, known))
  }
  return(do.call(rbind, checks))
}
