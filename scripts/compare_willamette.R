# Compare the complete Willamette release with the Census rebuild

# Libraries ----
packages <- c("here", "pkgload")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Missing required packages.")
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Verify ----
compare_cog_willamette(willamette_csv = here::here("data", "sources", "willamette-official",
  "extracted", "The Government Finance Database_All Data.csv"), output_dir = here::here("validation",
  "willamette"), data_dir = here::here("data", "cog"))
