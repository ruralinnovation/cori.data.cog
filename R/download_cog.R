#' Download the pinned Census finance release
#'
#' Downloads the official archives listed in the source manifest and checks
#' their MD5 hashes before extraction. No upload or credentials are involved.
#' Census can revise a file at the same URL; a changed hash requires review.
#'
#' @param source_dir Local directory for official source archives.
#' @return The source archive manifest, invisibly.
#' @export
#' @examples
#' \dontrun{download_cog()}
download_cog <- function(source_dir = "data/sources") {
  archives <- .cog_dictionary("source_archives.csv")
  for (i in seq_len(nrow(archives))) {
    path <- file.path(source_dir, archives$archive[i])
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    if (!file.exists(path))
      utils::download.file(archives$url[i], path, mode = "wb")
    if (unname(tools::md5sum(path)) != archives$md5[i]) {
      stop("Census archive changed or download incomplete: ", path, ". Review the release before updating its manifest.")
    }
    dest <- file.path(dirname(path), "extracted")
    .cog_unzip(path, dest)
    nested <- list.files(dest, "\\.zip$", recursive = TRUE, full.names = TRUE, ignore.case = TRUE)
    for (file in nested) .cog_unzip(file, dirname(file))
  }
  return(invisible(archives))
}

#' Extract an archive inside its own directory
#' @keywords internal
.cog_unzip <- function(path, dest) {
  entries <- utils::unzip(path, list = TRUE)$Name
  if (any(grepl("(^/|^[A-Za-z]:|(^|[/\\\\])\\.\\.([/\\\\]|$))", entries))) {
    stop("Unsafe archive member in ", path)
  }
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  utils::unzip(path, exdir = dest, overwrite = TRUE)
  return(invisible(dest))
}
