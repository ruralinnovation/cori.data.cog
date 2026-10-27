# Audit missing source inputs

# Libraries ----
packages <- c("here", "pkgload")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Missing required packages: ", paste(packages[!installed], collapse = ", "))
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Verify ----
cori.data.cog:::.cog_audit_missing_source_inputs(project_dir = here::here())
