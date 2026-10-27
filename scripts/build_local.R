# Build the complete pinned Census finance release

# Libraries ----
packages <- c("here", "pkgload")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Required packages are not installed: ", paste(packages[!installed],
  collapse = ", "))
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Extract ----
source_dir <- here::here("data", "sources")
data_dir <- here::here("data", "cog")
download_cog(source_dir)

# Transform ----
build_cog_local(source_dir, data_dir, vintage = "census_2026_07_v3")

# Verify ----
print(get_cog_coverage(data_dir))
stopifnot(all(validate_cog_snapshot(data_dir)$passed))
