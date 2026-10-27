# Attribute income differences

# Libraries ----
packages <- c("here", "pkgload")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Missing required packages: ", paste(packages[!installed], collapse = ", "))
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Verify ----
cori.data.cog:::.cog_attribute_income_differences(project_dir = here::here())
