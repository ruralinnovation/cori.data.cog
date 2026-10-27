# Independent checks against Census records and definitions

#' Audit a local build against its Census inputs
#'
#' Checks annual source lines, independent tax and transfer identities, and
#' historical published fields. This audit does not use Willamette values.
#' @inheritParams build_cog_local
#' @param vintage Completed vintage name, or `"latest"`.
#' @return A data frame of checks and failure counts.
#' @export
audit_cog_census <- function(source_dir = "data/sources", data_dir = "data/cog", vintage = "latest") {
  # These identities are independent of the production formula dictionary.
  path <- .cog_snapshot(data_dir, vintage)
  files <- utils::read.csv(file.path(path, "source_files.csv"), stringsAsFactors = FALSE)
  coverage <- utils::read.csv(file.path(path, "coverage.csv"))
  rules <- utils::read.csv(file.path(path, "harmonization_rules.csv"))
  con <- .cog_connect()
  on.exit(.cog_disconnect(con))
  checks <- list()
  for (year in coverage$year) {
    row <- files[files$year == year, ]
    h <- file.path(path, "harmonized", paste0("year=", year), "part-0.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW h AS SELECT * FROM read_parquet(",
      .cog_string(h), ", hive_partitioning=false)"))
    historical <- row$layout == "historical"
    raw <- file.path(path, "raw", paste0("year=", year), if (historical)
      "wide.parquet"
    else "items.parquet")
    DBI::dbExecute(con, paste0("CREATE OR REPLACE VIEW r AS SELECT * FROM read_parquet(",
      .cog_string(raw), ", hive_partitioning=false)"))
    if (historical) {
      fields <- DBI::dbListFields(con, "r")
      names <- .cog_sas_name(fields)
      keep <- names %in% DBI::dbListFields(con, "h") & !names %in% rules$variable[rules$stage ==
        "common"]
      predicates <- paste0("cast(r.", .cog_name(fields[keep]), " AS DOUBLE) IS DISTINCT FROM h.",
        .cog_name(names[keep]))
      sql <- paste0("SELECT count(*) n FROM r JOIN h ON r.ID=h.source_id WHERE ", paste(predicates,
        collapse = " OR "))
      checks[[length(checks) + 1L]] <- data.frame(year, check = "historical_published_fields",
        failures = DBI::dbGetQuery(con, sql)$n)
    }
    else {
      original <- readLines(file.path(source_dir, row$finance_a), warn = FALSE)
      retained <- DBI::dbGetQuery(con, "SELECT source_text FROM r ORDER BY source_row")$source_text
      checks[[length(checks) + 1L]] <- data.frame(year, check = "every_original_item_line",
        failures = as.integer(!identical(original, retained)))
      rm(original, retained)
      identities <- list(Total_Income_Taxes = c("T40", "T41"), Elem_Educ_IG_Local_Govts = c("M12",
        "Q12"), Health_Direct_Expend = c("E27", "E32", "F27", "F32", "G27", "G32"),
        Tot_Local_IG_Rev = c("D11", "D21", "D30", "D42", "D46", "D50", "D79", "D80",
         "D89", "D91", "D92", "D93", "D94"))
      for (variable in names(identities)) {
        sql <- paste0(paste0(
          "SELECT count(*) n FROM h LEFT JOIN (SELECT source_id, sum(value) ",
          "expected FROM r WHERE variable IN ("
        ),
         paste(.cog_string(identities[[variable]]), collapse = ","), ") GROUP BY source_id) x USING(source_id) WHERE h.",
         .cog_name(variable), " IS DISTINCT FROM x.expected")
        checks[[length(checks) + 1L]] <- data.frame(year, check = variable, failures = DBI::dbGetQuery(con,
         sql)$n)
      }
      categories <- c(Total_Expenditure = "left(variable,1) IN ('E','F','G','I','J','L','M','Q','S') OR variable IN ('X11','X12','Y05','Y06','Y14','Y53')",
        Total_IG_Expenditure = "left(variable,1) IN ('L','M','Q','S')", IG_Exp_To_Local_Govts = "left(variable,1) IN ('M','Q')",
        General_Expenditure = "left(variable,1) IN ('E','F','G','I','J','L','M','Q','S') AND try_cast(substr(variable,2,2) AS INTEGER) < 90")
      for (variable in names(categories)) {
        sql <- paste0("SELECT count(*) n FROM h LEFT JOIN (SELECT source_id, sum(value) expected FROM r WHERE ",
         categories[[variable]], " GROUP BY source_id) x USING(source_id) WHERE h.",
         .cog_name(variable), " IS DISTINCT FROM x.expected")
        checks[[length(checks) + 1L]] <- data.frame(year, check = paste0(variable,
         "_Census_categories"), failures = DBI::dbGetQuery(con, sql)$n)
      }
      sql <- paste0(
        "SELECT count(*) n FROM h LEFT JOIN (SELECT source_id, value FROM r ",
        "WHERE variable='Q12') q USING(source_id) WHERE ",
        "h.Elem_Educ_IG_Sch_to_Sch IS DISTINCT FROM CASE WHEN ",
        "h.government_type='5' THEN q.value ELSE NULL END"
      )
      checks[[length(checks) + 1L]] <- data.frame(year, check = "school_transfer_recipient_scope",
        failures = DBI::dbGetQuery(con, sql)$n)
    }
  }
  result <- do.call(rbind, checks)
  result$passed <- result$failures == 0
  return(result)
}
