# Package reference ----

test_that("expanded codebooks preserve variable tables and family filters", {
  variables <- get_cog_codebook(family = "taxes")
  reference <- get_cog_codebook(family = "taxes", section = "all")
  expect_identical(names(reference), c("variables", "methodology", "functions"))
  expect_identical(reference$variables, variables)
  expect_identical(reference$methodology, get_cog_codebook(section = "methodology"))
  expect_identical(reference$functions, get_cog_codebook(section = "functions"))
  raw <- get_cog_codebook("raw", "taxes", section = "all")
  expect_identical(raw$variables, get_cog_codebook("raw", "taxes"))
  expect_true("T01" %in% raw$variables$variable)
  expect_error(get_cog_codebook(section = "unknown"), "arg")
})

test_that("methodology and functions are available without a local vintage", {
  absent <- tempfile("cog-no-data-")
  methods <- get_cog_codebook(data_dir = absent, section = "methodology")
  expect_identical(names(methods), c("topic", "description"))
  expect_true(all(c("Missing values", "County aggregation", "Reproducibility") %in% methods$topic))
  expect_true(all(nzchar(methods$description)))
  functions <- get_cog_codebook(data_dir = absent, section = "functions")
  exports <- getNamespaceExports("cori.data.cog")
  expect_setequal(functions[["function"]], exports)
  expect_equal(anyDuplicated(functions[["function"]]), 0L)
  expect_true(all(nzchar(functions$description)))
  expect_false(dir.exists(absent))
})

test_that("combined references use the requested vintage dictionary", {
  root <- .cog_example_data()
  on.exit(unlink(root, recursive = TRUE))
  path <- file.path(root, "data_processed", "vintage_example", "harmonized_variables.csv")
  dictionary <- utils::read.csv(path, check.names = FALSE)
  dictionary$description[dictionary$variable == "Property_Tax"] <- "Vintage-specific description"
  utils::write.csv(dictionary, path, row.names = FALSE)
  reference <- get_cog_codebook(family = "taxes", data_dir = root,
    vintage = "example", section = "all")
  expect_identical(reference$variables, get_cog_codebook(family = "taxes", data_dir = root,
    vintage = "example"))
  expect_equal(reference$variables$description[reference$variables$variable == "Property_Tax"],
    "Vintage-specific description")
})

test_that("attribution identifies the source, package scope and Rural Dataverse", {
  attribution <- get_attribution()
  expect_identical(names(attribution), c("source", "scope", "project", "links"))
  expect_match(attribution$source, "US Census Bureau", fixed = TRUE)
  expect_match(attribution$scope, "related annual government finance", fixed = TRUE)
  expect_match(attribution$project, "Center on Rural Innovation's Rural Dataverse", fixed = TRUE)
  expect_identical(unname(attribution$links["rural_dataverse"]), "https://dataverse.ruralinnovation.us/")
})
