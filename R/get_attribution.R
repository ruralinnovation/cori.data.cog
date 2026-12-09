# Source and project attribution ----

#' Get source and project attribution
#'
#' Describes the Census of Governments, the finance data provided by this
#' package and its place in the Center on Rural Innovation's Rural Dataverse.
#' No downloaded data or network connection is required.
#'
#' @return A list containing `source`, `scope` and `project` descriptions and
#'   a named character vector of `links`. For the package's bibliographic
#'   citation, use `citation("cori.data.cog")`.
#' @seealso [get_cog_codebook()]
#' @export
#' @examples
#' get_attribution()
#' attribution <- get_attribution()
#' attribution$links["rural_dataverse"]
get_attribution <- function() {
  return(list(
    source = paste(
      "The US Census Bureau's Census of Governments describes the organization,",
      "employment and finances of state and local governments. It is conducted",
      "every five years, in years ending in 2 and 7."
    ),
    scope = paste(
      "cori.data.cog provides raw records and harmonized indicators from the",
      "Census of Governments finance files and related annual government finance",
      "data. It covers revenues, expenditures, taxes, service charges, debt and",
      "assets; the separate employment and organization datasets are not included."
    ),
    project = paste(
      "cori.data.cog is part of the Center on Rural Innovation's Rural Dataverse,",
      "a collection of data, tools, research and analysis for understanding rural communities."
    ),
    links = c(
      census_of_governments = "https://www.census.gov/programs-surveys/cog/about.html",
      government_finance = "https://www.census.gov/programs-surveys/gov-finances.html",
      rural_dataverse = "https://dataverse.ruralinnovation.us/",
      cori = "https://ruralinnovation.us/"
    )
  ))
}
