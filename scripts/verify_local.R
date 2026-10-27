# Verify a completed Census finance vintage

# Libraries ----
packages <- c("here", "pkgload", "testthat")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Missing required packages.")
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Verify ----
testthat::test_local(here::here())
checks <- validate_cog_snapshot(data_dir = here::here("data", "cog"))
stopifnot(all(checks$passed))
print(get_cog_coverage(data_dir = here::here("data", "cog")))
