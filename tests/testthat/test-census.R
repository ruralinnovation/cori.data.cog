test_that("SAS sums ignore missing terms but retain all-missing results", {
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  x <- list(A = "NULL::DOUBLE", B = "10", C = "3")
  expect_equal(DBI::dbGetQuery(con, paste("SELECT", .cog_formula("sum(A, B, - C)", x), "AS value"))$value, 7)
  expect_true(is.na(DBI::dbGetQuery(con, paste("SELECT", .cog_formula("sum(A, A)", x), "AS value"))$value))
  expect_true(is.na(DBI::dbGetQuery(con, paste("SELECT", .cog_formula(".", x), "AS value"))$value))
  expect_error(.cog_formula("system('bad')", x), "Unsupported")
  expect_error(.cog_formula("D", x), "Unresolved")
})

test_that("fixed-width readers preserve IDs, numeric-first codes, negative values and flags", {
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  for (year in c(2012, 2013, 2022, 2024)) {
    id <- if (year < 2017) "01100100100000" else "011001123456"
    file <- tempfile()
    lines <- paste0(id, c("19U", "T01"), sprintf("%12d", c(-45, 12)), year, c("R", if (year == 2024) "AI" else "I"))
    writeLines(lines, file)
    .cog_items(con, file, year)
    out <- DBI::dbGetQuery(con, "SELECT * FROM items ORDER BY source_row")
    expect_identical(out$source_id, rep(id, 2))
    expect_equal(out$value, c(-45, 12))
    expect_identical(out$source_text, lines)
    expect_identical(out$flag[2], if (year == 2024) "AI" else "I")
    writeLines(c(lines, lines[1]), file)
    expect_error(.cog_items(con, file, year), "Duplicate source keys")
    writeLines(sub("19U", "!!!", lines[1]), file)
    expect_error(.cog_items(con, file, year), "Invalid Census")
    unlink(file)
  }
})

test_that("the full dictionary and families retain source names and units", {
  book <- get_cog_codebook()
  expect_equal(nrow(book), 576)
  expect_false(anyDuplicated(book$variable) > 0)
  expect_true(all(book$unit == "thousands of nominal dollars"))
  expect_true(all(get_cog_codebook(family = "taxes")$variable %in% get_cog_codebook(family = "revenue")$variable))
  expect_true("Property_Tax" %in% book$variable)
  expect_false("prop_tax" %in% book$variable)
  expect_true(all(c("T01", "Property Tax", "19U") %in% get_cog_codebook("raw")$variable))
  expect_equal(.cog_sas_name("Hous & Com-Direct Exp"), "Hous___Com_Direct_Exp")
})

test_that("query collection refuses an oversized result without truncation", {
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  expect_error(.cog_collect(con, "SELECT * FROM range(10)", 5), "10 rows")
  expect_equal(nrow(.cog_collect(con, "SELECT * FROM range(10)", 10)), 10)
})

test_that("all financial and source readers return uncapped results by default", {
  readers <- list(get_government_revenue, get_government_expenditures,
    get_government_taxes, get_government_service_charges, get_government_debt,
    get_government_assets, read_cog, read_cog_source, get_cog_directory)
  for (reader in readers) expect_identical(formals(reader)$max_rows, quote(Inf))
  con <- .cog_connect()
  on.exit(.cog_disconnect(con))
  out <- .cog_collect(con, "SELECT i FROM range(1000001) AS x(i)", Inf)
  expect_equal(nrow(out), 1000001)
  expect_equal(as.numeric(out$i[c(1, nrow(out))]), c(0, 1000000))
  for (invalid in list(NULL, NA_real_, 0, -Inf, "Inf", c(1, 2))) {
    expect_error(.cog_collect(con, "SELECT 1", invalid), "positive number or Inf")
  }
})

test_that("entity and county readers retain missingness and separate government types", {
  root <- tempfile()
  out <- file.path(root, "data_processed", "vintage_test")
  dir.create(out, recursive = TRUE)
  on.exit(unlink(root, recursive = TRUE))
  writeLines("vintage_test", file.path(dirname(out), "_LATEST"))
  writeLines('{"schema_version":2}', file.path(out, "manifest.json"))
  utils::write.csv(data.frame(year = 2024), file.path(out, "coverage.csv"), row.names = FALSE)
  for (layer in c("raw", "harmonized")) file.copy(system.file("extdata", paste0(layer, "_variables.csv"), package = "cori.data.cog"), out)
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
  h <- data.frame(source_id = c("011001123456", "012001123457", "014001123458", "010000123459"),
    government_id = paste0("pid:", 123456:123459), government_type = c("1", "2", "4", "0"),
    government_name = c("County", "Town", "District", "State"), geoid = c("01001", "01001", "01001", NA),
    geoid_basis = "source_directory", geoid_reference_year = 2024L, year = 2024L,
    source_row = NA_integer_, source_file = "finance.txt", Property_Tax = c(10, 20, NA, 900))
  DBI::dbWriteTable(con, "h", h)
  .cog_copy(con, "SELECT * FROM h", file.path(out, "harmonized", "year=2024", "part-0.parquet"))
  raw <- data.frame(source_id = h$source_id, variable = "T01", value = h$Property_Tax, flag = "R", source_row = 1:4)
  DBI::dbWriteTable(con, "r", raw)
  .cog_copy(con, "SELECT * FROM r", file.path(out, "raw", "year=2024", "items.parquet"))
  dta <- get_government_taxes(variables = "Property_Tax", data_dir = root)
  expect_equal(nrow(dta), 4)
  expect_equal(sum(dta$value, na.rm = TRUE), 930)
  county <- get_government_taxes(variables = "Property_Tax", aggregation = "county", data_dir = root)
  expect_equal(nrow(county), 1)
  expect_true(is.na(county$value))
  expect_equal(as.numeric(county$n_records), 3)
  expect_equal(as.numeric(county$n_reported), 2)
  types <- get_government_taxes(variables = "Property_Tax", aggregation = "government_type", data_dir = root)
  expect_equal(nrow(types), 3)
  expect_equal(read_cog("raw", "T01", data_dir = root)$value, h$Property_Tax)
  DBI::dbWriteTable(con, "r", raw[-3, ], overwrite = TRUE)
  unlink(file.path(out, "raw", "year=2024", "items.parquet"))
  .cog_copy(con, "SELECT * FROM r", file.path(out, "raw", "year=2024", "items.parquet"))
  raw_county <- read_cog("raw", "T01", aggregation = "county", data_dir = root)
  expect_true(is.na(raw_county$value))
  expect_equal(as.numeric(raw_county$n_records), 3)
  expect_equal(as.numeric(raw_county$n_reported), 2)
  expect_equal(nrow(read_cog("raw", "T01", data_dir = root)), 3)
  expect_error(read_cog(variables = "unknown", data_dir = root), "Unknown variables")
  expect_error(read_cog(variables = "Property_Tax", years = 1968, data_dir = root), "not in this vintage")
  expect_error(read_cog(variables = "Property_Tax", geoids = 1001, data_dir = root), "five-character")
  expect_error(get_government_debt(variables = "Property_Tax", data_dir = root), "outside")
})

test_that("full-variable benchmarking reports changed values and ambiguous keys", {
  root <- tempfile()
  out <- file.path(root, "data_processed", "vintage_test")
  dir.create(out, recursive = TRUE)
  on.exit(unlink(root, recursive = TRUE))
  writeLines("vintage_test", file.path(dirname(out), "_LATEST"))
  writeLines('{"schema_version":2}', file.path(out, "manifest.json"))
  utils::write.csv(data.frame(year = 2024), file.path(out, "coverage.csv"), row.names = FALSE)
  file.copy(system.file("extdata", "harmonized_variables.csv", package = "cori.data.cog"), out)
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
  variables <- get_cog_codebook()$variable
  h <- as.data.frame(matrix(NA_real_, nrow = 3, ncol = length(variables)))
  names(h) <- variables
  h$Property_Tax <- c(10, 20, 30)
  h$source_id <- c("011001123456", "012001123457", "014001123458")
  DBI::dbWriteTable(con, "h", h)
  .cog_copy(con, "SELECT * FROM h", file.path(out, "harmonized", "year=2024", "part-0.parquet"))
  b <- h[, variables]
  b$GOVSid <- ""
  b$FIPSid <- paste0("00", h$source_id)
  b$Year4 <- 2024
  b$Property_Tax[1] <- 11
  b <- rbind(b, b[3, ])
  file <- file.path(root, "benchmark.csv")
  utils::write.csv(b, file, row.names = FALSE, na = "")
  dest <- file.path(root, "comparison")
  compare_cog_willamette(file, dest, data_dir = root)
  counts <- utils::read.csv(file.path(dest, "comparison_2024.csv"))
  expect_equal(nrow(counts), 576)
  expect_equal(counts$different[counts$variable == "Property_Tax"], 1)
  expect_equal(counts$equal_nonmissing[counts$variable == "Property_Tax"], 1)
  keys <- utils::read.csv(file.path(dest, "key_coverage.csv"))
  expect_equal(keys$matched_keys, 2)
  expect_equal(keys$ambiguous_benchmark_keys, 1)
})

test_that("malformed directory identifiers remain visible without invented metadata", {
  file <- tempfile()
  on.exit(unlink(file))
  line <- paste0("20173224962W", strrep(" ", 134))
  writeLines(line, file)
  dta <- .cog_directory(file, 2018)
  expect_equal(nrow(dta), 1)
  expect_identical(dta$source_text, line)
  expect_identical(dta$directory_status, "invalid_identifier")
  expect_true(is.na(dta$geoid))
  expect_true(is.na(dta$government_type))
  expect_true(is.na(dta$government_name))
})

test_that("audited expenditure rules count each item once and separate sectors", {
  rules <- .cog_dictionary("harmonization_rules.csv")
  modern <- rules[rules$stage == "modern", ]
  codes <- unique(unlist(regmatches(modern$formula,
    gregexpr("(?<![A-Za-z_0-9])_?[A-Z0-9]{3}(?![A-Za-z_0-9])", modern$formula, perl = TRUE))))
  inputs <- stats::setNames(as.list(rep("NULL::DOUBLE", length(codes))), codes)
  for (code in c("E44", "E23", "M52", "Q12", "Y05", "E91", "F91")) {
    inputs[[code]] <- as.character(c(E44=10, E23=20, M52=5, Q12=3, Y05=30, E91=40, F91=0)[[code]])
  }
  expressions <- .cog_expressions(inputs, modern)
  expressions <- .cog_expressions(expressions, rules[rules$stage == "common", ])
  expected <- c(Total_Expenditure=108, Total_IG_Expenditure=8,
    IG_Exp_To_Local_Govts=8, General_Expenditure=38, Direct_General_Expend=30,
    Total_Current_Expend=108, General_Current_Expend=38)
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  for (variable in names(expected)) {
    value <- DBI::dbGetQuery(con, paste0("SELECT ", expressions[[variable]], " AS value"))$value
    expect_equal(value, unname(expected[variable]), info = variable)
  }
  for (variable in c("Total_Expenditure", "Total_IG_Expenditure", "IG_Exp_To_Local_Govts")) {
    formula <- modern$formula[modern$variable == variable]
    terms <- trimws(strsplit(substr(formula, 5, nchar(formula)-1), ",", fixed = TRUE)[[1]])
    expect_equal(anyDuplicated(terms), 0, info = variable)
  }
})


test_that("Census income and individual-unit transfers use the documented scope", {
  rules <- .cog_dictionary("harmonization_rules.csv")
  modern <- rules[rules$stage == "modern", ]
  codes <- unique(unlist(regmatches(modern$formula,
    gregexpr("(?<![A-Za-z_0-9])_?[A-Z0-9]{3}(?![A-Za-z_0-9])", modern$formula, perl = TRUE))))
  inputs <- stats::setNames(as.list(rep("NULL::DOUBLE", length(codes))), codes)
  values <- c(T40=7, T41=3, T50=100, T51=200, T53=300, T99=400,
    D11=12, E27=20, F27=4, M27=2, Q12=8, Q18=6, M91=30)
  for (code in names(values)) inputs[[code]] <- as.character(values[[code]])
  expressions <- .cog_expressions(inputs, modern)
  con <- .cog_connect()
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  expected <- c(Total_Income_Taxes=10, Total_IG_Revenue=12, Tot_Local_IG_Rev=12,
    Total_Revenue=1022, Health_Total_Expend=26, Health_Direct_Expend=24,
    Total_Expenditure=70, General_Expenditure=40, IG_Exp_To_Local_Govts=46,
    Elem_Educ_IG_Local_Govts=8)
  for (variable in names(expected)) {
    value <- DBI::dbGetQuery(con, paste0("SELECT ", expressions[[variable]], " AS value"))$value
    expect_equal(value, unname(expected[variable]), info = variable)
  }
})

test_that("scratch databases open quietly and are removed when their connection closes", {
  expect_silent(con <- .cog_connect())
  path <- attr(con, "cog_scratch_path")
  DBI::dbExecute(con, "CREATE TABLE example AS SELECT 1 AS value")
  expect_true(file.exists(path))
  .cog_disconnect(con)
  expect_false(file.exists(path))
})

test_that("the vignette fixture uses the source processor and public readers", {
  root <- .cog_example_data()
  on.exit(unlink(root, recursive = TRUE))
  raw <- get_government_taxes(layer = "raw", variables = "T01", data_dir = root)
  entity <- get_government_taxes(variables = "Property_Tax", data_dir = root)
  county <- get_government_taxes(layer = "raw", variables = "T01", aggregation = "county", data_dir = root)
  expect_equal(nrow(raw), 2)
  expect_equal(nrow(entity), 3)
  expect_true(is.na(county$value))
  expect_equal(as.numeric(county$n_records), 3)
  expect_equal(as.numeric(county$n_reported), 2)
})

test_that("remote manifests cannot escape the local cache or cross prefixes", {
  x <- data.frame(path = c("manifest.json", "coverage.csv", "harmonized_variables.csv", "raw_variables.csv"),
    key = paste0("data_processed/vintage_test/", c("manifest.json", "coverage.csv", "harmonized_variables.csv", "raw_variables.csv")),
    bytes = 1, md5 = strrep("0", 32))
  expect_silent(.cog_check_release_files(x, "vintage_test"))
  bad <- x
  bad$path[1] <- "../outside"
  expect_error(.cog_check_release_files(bad, "vintage_test"), "Unsafe")
  bad <- x
  bad$key[1] <- "data_processed/another/manifest.json"
  expect_error(.cog_check_release_files(bad, "vintage_test"), "Unexpected")
  expect_error(.cog_check_release_files(x[c(1,1,2:4),], "vintage_test"), "Invalid release entries")
})
