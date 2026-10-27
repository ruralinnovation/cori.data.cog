# Full-file comparison against the published Willamette release
# Comparison data never enter the production build.

#' Compare every harmonized indicator with a Willamette release
#'
#' Compares all overlapping years and all 576 indicators on unambiguous
#' government identifiers. Reports unmatched and ambiguous keys separately.
#' Differences are reported without changing either source.
#'
#' @param willamette_csv Path to the complete published Willamette CSV.
#' @param output_dir New or existing local comparison directory.
#' @inheritParams read_cog
#' @return Paths to comparison results, invisibly.
#' @export
compare_cog_willamette <- function(willamette_csv, output_dir = "validation/willamette", data_dir = "data/cog",
  vintage = "latest") {
  path <- .cog_snapshot(data_dir, vintage)
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  message("Hashing the full Willamette comparison source")
  source_hash <- unname(tools::md5sum(willamette_csv))
  con <- .cog_connect()
  on.exit(.cog_disconnect(con), add = TRUE)
  variables <- get_cog_codebook(data_dir = data_dir, vintage = vintage)$variable
  message("Reading the comparison schema")
  header <- names(utils::read.csv(text = readLines(willamette_csv, n = 1, warn = FALSE),
    nrows = 0, check.names = FALSE))
  if (!all(variables %in% header))
    stop("Willamette file lacks required financial indicators.")
  types <- ifelse(header %in% variables, "DOUBLE", "VARCHAR")
  schema <- paste0(.cog_string(header), ":", .cog_string(types), collapse = ",")
  cache <- file.path(output_dir, "willamette.parquet")
  hashfile <- file.path(output_dir, "willamette.md5")
  if (file.exists(cache)) {
    if (!file.exists(hashfile) || readLines(hashfile, n = 1) != source_hash)
      stop("Comparison cache belongs to another source release.")
  }
  else {
    query <- paste0("SELECT *, try_cast(Year4 AS INTEGER) AS year, CASE WHEN try_cast(Year4 AS INTEGER)<=2016 ",
      paste0(
        "THEN nullif(lpad(GOVSid,9,'0'),'000000000') ELSE ",
        "nullif(right(FIPSid,6),'') END match_id FROM read_csv("
      ),
      .cog_string(willamette_csv), ", header=true, auto_detect=false, delim=',', quote='\"', escape='\"', ",
      "columns={", schema, "}, nullstr=['','.'], parallel=false)")
    message("Converting the comparison file to bounded Parquet row groups")
    .cog_copy(con, query, cache)
    writeLines(source_hash, hashfile)
  }
  DBI::dbExecute(con, paste0("CREATE VIEW benchmark AS SELECT * FROM read_parquet(", .cog_string(cache),
    ")"))
  totals <- DBI::dbGetQuery(con, paste0(
    "SELECT year, count(*) n_records, count(*) FILTER(WHERE match_id IS ",
    "NULL) missing_ids FROM benchmark GROUP BY year ORDER BY year"
  ))
  utils::write.csv(totals, file.path(output_dir, "benchmark_coverage.csv"), row.names = FALSE)
  source_years <- utils::read.csv(file.path(path, "coverage.csv"))$year
  years <- intersect(source_years, stats::na.omit(totals$year))
  batches <- split(variables, ceiling(seq_along(variables)/24))
  .cog_cache_comparison(con, cache, output_dir, batches, source_hash)
  key_results <- list()
  for (year in years) {
    message("Comparing all indicators for ", year)
    batch_path <- file.path(output_dir, "by_indicator_batch", "batch_1", paste0("year=",
      year), "*.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW benchmark_year AS SELECT * FROM read_parquet(",
      .cog_string(batch_path), ", hive_partitioning=true)"))
    source <- file.path(path, "harmonized", paste0("year=", year), "part-0.parquet")
    key <- if (year <= 2016)
      "substr(source_id,1,9)"
    else "right(source_id,6)"
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW census AS SELECT *, ", key, " match_id FROM read_parquet(",
      .cog_string(source), ", hive_partitioning=false)"))
    DBI::dbExecute(con, paste0("CREATE OR REPLACE TABLE b_keys AS SELECT match_id, count(*) n FROM benchmark_year WHERE year=",
      year, " GROUP BY match_id"))
    DBI::dbExecute(con, "CREATE OR REPLACE TABLE c_keys AS SELECT match_id, count(*) n FROM census GROUP BY match_id")
    key_counts <- DBI::dbGetQuery(con, paste0(
      "SELECT count(*) FILTER(WHERE b.n=1 AND c.n=1 AND b.match_id IS NOT ",
      "NULL) matched_keys, count(*) FILTER(WHERE b.n>1) ",
      "ambiguous_benchmark_keys, count(*) FILTER(WHERE c.n>1) ",
      "ambiguous_census_keys, coalesce(sum(b.n) FILTER(WHERE c.match_id IS ",
      "NULL),0) benchmark_only_records, coalesce(sum(c.n) FILTER(WHERE ",
      "b.match_id IS NULL),0) census_only_records FROM b_keys b FULL JOIN ",
      "c_keys c USING(match_id)"
    ))
    key_results[[as.character(year)]] <- cbind(year = year, key_counts)
    results <- list()
    for (batch_index in seq_along(batches)) {
      batch <- batches[[batch_index]]
      batch_path <- file.path(output_dir, "by_indicator_batch", paste0("batch_", batch_index),
        paste0("year=", year), "*.parquet")
      DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW benchmark_values AS SELECT * FROM read_parquet(",
        .cog_string(batch_path), ", hive_partitioning=true)"))
      columns <- unlist(lapply(seq_along(batch), function(i) {
        a <- paste0("c.", .cog_name(batch[i]))
        b <- paste0("b.", .cog_name(batch[i]))
        return(c(paste0("count(*) FILTER(WHERE ", a, " IS NOT NULL AND ", b, " IS NOT NULL) AS paired_",
         i), paste0("count(*) FILTER(WHERE ", a, " = ", b, ") AS equal_", i), paste0("count(*) FILTER(WHERE ",
         a, " IS NULL AND ", b, " IS NULL) AS missing_", i), paste0("count(*) FILTER(WHERE ",
         a, " IS DISTINCT FROM ", b, ") AS different_", i), paste0("count(*) FILTER(WHERE ",
         a, " IS NULL AND ", b, " = 0) AS missing_zero_", i), paste0("count(*) FILTER(WHERE ",
         a, " IS NULL AND ", b, " <> 0) AS missing_nonzero_", i), paste0("count(*) FILTER(WHERE ",
         a, " IS NOT NULL AND ", b, " IS NULL) AS present_missing_", i)))
      }))
      query <- paste0("SELECT ", paste(columns, collapse = ","), " FROM census c JOIN c_keys ck ON c.match_id=ck.match_id AND ck.n=1 ",
        "JOIN benchmark_values b ON c.match_id=b.match_id AND b.year=", year, " JOIN b_keys bk ON b.match_id=bk.match_id AND bk.n=1")
      counts <- DBI::dbGetQuery(con, query)
      values <- matrix(as.numeric(counts[1, ]), ncol = 7, byrow = TRUE)
      results[[length(results) + 1]] <- data.frame(year = year, variable = batch, paired_nonmissing = values[,
        1], equal_nonmissing = values[, 2], both_missing = values[, 3], different = values[,
        4], census_missing_willamette_zero = values[, 5], census_missing_willamette_nonzero = values[,
        6], census_present_willamette_missing = values[, 7])
    }
    utils::write.csv(do.call(rbind, results), file.path(output_dir, paste0("comparison_",
      year, ".csv")), row.names = FALSE)
    utils::write.csv(do.call(rbind, key_results), file.path(output_dir, "key_coverage.csv"),
      row.names = FALSE)
  }
  jsonlite::write_json(list(willamette_csv = basename(willamette_csv), md5 = source_hash,
    census_vintage = basename(path), compared_years = years, indicators = length(variables),
    compared_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)), file.path(output_dir,
    "manifest.json"), pretty = TRUE, auto_unbox = TRUE)
  return(invisible(output_dir))
}

#' Partition comparison values in bounded batches
#' @keywords internal
.cog_cache_comparison <- function(con, cache, output_dir, batches, source_hash) {
  DBI::dbExecute(con, "SET partitioned_write_max_open_files=64")
  DBI::dbExecute(con, "SET partitioned_write_flush_threshold=65536")
  for (i in seq_along(batches)) {
    dest <- file.path(output_dir, "by_indicator_batch", paste0("batch_", i))
    marker <- file.path(dest, "_SOURCE_MD5")
    if (file.exists(marker) && identical(readLines(marker, n = 1), source_hash))
      next
    if (dir.exists(dest))
      stop("Incomplete or mismatched comparison cache: ", dest)
    dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
    columns <- paste(.cog_name(c("year", "match_id", batches[[i]])), collapse = ",")
    DBI::dbExecute(con, paste0("COPY (SELECT ", columns, " FROM read_parquet(", .cog_string(cache),
      ")) TO ", .cog_string(dest), " (FORMAT PARQUET, PARTITION_BY(year), COMPRESSION ZSTD, ROW_GROUP_SIZE 8192)"))
    writeLines(source_hash, marker)
  }
  return(invisible(TRUE))
}
