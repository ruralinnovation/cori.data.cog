# Check source fidelity independently of the Willamette comparison

# Libraries ----
packages <- c("here", "pkgload")
installed <- packages %in% rownames(installed.packages())
if (any(!installed)) stop("Missing required packages: ", paste(packages[!installed], collapse = ", "))
invisible(lapply(packages, function(pkg) library(pkg, character.only = TRUE)))
pkgload::load_all(here::here())

# Verify ----
checks <- audit_cog_census()
utils::write.csv(checks, here::here("validation", "census_alignment_checks.csv"), row.names = FALSE)
stopifnot(all(checks$passed))
print(table(checks$passed))
counts <- utils::read.csv(here::here("validation", "source_record_counts.csv"))
coverage <- get_cog_coverage()
finance <- counts[counts$part != "directory", ]
expected <- coverage$source_records[match(finance$year, coverage$year)]
stopifnot(all(finance$source_rows == expected))
