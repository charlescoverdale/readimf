# What the IMF publishes: its list of data flows, their dimensions and the codes.

# The list of data flows, kept for the session.
.imf_env <- new.env(parent = emptyenv())

#' List the IMF's databases
#'
#' Every database ("data flow") that the IMF's service has. The list is downloaded
#' once per session.
#'
#' A data flow whose id ends in `_VINTAGE` is a database as it stood in an earlier
#' month.
#'
#' @param refresh `TRUE` downloads the list again.
#' @return A data frame with columns `id`, `name`, `agency` (the IMF department
#'   that owns it) and `version`.
#' @examples
#' \donttest{
#' try({
#'   flows <- imf_dataflows()
#'   head(flows)
#' })
#' }
#' @seealso [imf_search()] to look for a word, [imf_data()] to download.
#' @export
imf_dataflows <- function(refresh = FALSE) {
  if (!isTRUE(refresh) && !isFALSE(refresh)) {
    cli::cli_abort("{.arg refresh} must be TRUE or FALSE.", call = NULL)
  }
  if (refresh || is.null(.imf_env$dataflows)) {
    x <- .imf_get_json("dataflow", "dataflows", "list of data flows")
    .imf_env$dataflows <- data.frame(id = .imf_field(x, "id"), name = .imf_field(x, "name"),
                                     agency = .imf_field(x, "agencyID"), version = .imf_field(x, "version"))
  }
  .imf_env$dataflows
}

#' Search the IMF's databases
#'
#' Look for a word in the ids and names of the databases that [imf_dataflows()]
#' lists. It does not look inside them: for a series, find its database and then use
#' [imf_codelist()].
#'
#' @param pattern Text to look for, or a regular expression. Case does not matter.
#' @return The matching rows of [imf_dataflows()]. No rows if nothing matches.
#' @examples
#' \donttest{
#' try({
#'   imf_search("consumer price")
#'   imf_search("balance of payments")
#' })
#' }
#' @export
imf_search <- function(pattern) {
  if (!is.character(pattern) || length(pattern) != 1L || is.na(pattern) || !nzchar(pattern)) {
    cli::cli_abort("{.arg pattern} must be one word or phrase, such as {.val consumer price}.", call = NULL)
  }
  works <- tryCatch({ grepl(pattern, ""); TRUE }, error = function(e) FALSE, warning = function(w) FALSE)
  if (!works) {
    cli::cli_abort(c("{.arg pattern} is not a valid regular expression: {.val {pattern}}.",
                     i = "Put two backslashes before a bracket or other special character."), call = NULL)
  }
  catalogue <- imf_dataflows()
  out <- catalogue[grepl(pattern, paste(catalogue$id, catalogue$name), ignore.case = TRUE), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# The id and owner of a data flow, from the catalogue unless both are given.
.imf_find_flow <- function(dataflow, agency) {
  dataflow <- .imf_id(dataflow, "dataflow", "CPI")
  if (!is.null(agency)) return(list(id = dataflow, agency = .imf_id(agency, "agency", "IMF.STA")))
  catalogue <- imf_dataflows()
  hit <- match(toupper(dataflow), catalogue$id)
  if (is.na(hit)) {
    cli::cli_abort(c("The IMF has no data flow {.val {dataflow}}.",
                     i = "{.fn imf_search} finds data flows by name."), class = "readimf_no_data", call = NULL)
  }
  list(id = catalogue$id[hit], agency = catalogue$agency[hit])
}

#' What a key is made of
#'
#' The dimensions of a database, such as country, indicator and frequency, in the
#' order in which a key for [imf_data()] needs them.
#'
#' @param dataflow Id of a data flow, for example `"WEO"` or `"CPI"`.
#' @param agency The IMF department that owns it. Looked up if `NULL`.
#' @return A data frame with columns `position` (counting from zero) and
#'   `dimension`.
#' @examples
#' \donttest{
#' try({
#'   imf_dimensions("WEO")
#' })
#' }
#' @seealso [imf_codelist()] for the codes of a dimension.
#' @export
imf_dimensions <- function(dataflow, agency = NULL) {
  flow <- .imf_find_flow(dataflow, agency)
  what <- paste0("data flow ", flow$id, " from ", flow$agency)
  x <- .imf_get_json(sprintf("dataflow/%s/%s/+?references=datastructure", flow$agency, flow$id),
                     "dataStructures", what)
  dims <- x[[1L]]$dataStructureComponents$dimensionList$dimensions
  if (length(dims) == 0L) .imf_unreadable(what)
  data.frame(position = seq_along(dims) - 1L, dimension = .imf_field(dims, "id"))
}

#' The codes of a dimension
#'
#' Download one of the IMF's lists of codes, such as its countries, or the
#' indicators in a database.
#'
#' Countries are in `"CL_COUNTRY"`, owned by `"IMF"`. For most databases the
#' indicators are in a list named after it and owned by the same department:
#' `imf_codelist("CL_BOP_INDICATOR", agency = "IMF.STA")` for the balance of
#' payments, for example. [imf_dataflows()] gives the department. If there is no
#' such list, download the data with `NULL` for the dimension, and look at the codes
#' that come back.
#'
#' @param id Id of the list, for example `"CL_COUNTRY"` or `"CL_WEO_INDICATOR"`.
#' @param agency The IMF department that owns it, for example `"IMF"` (the default),
#'   `"IMF.STA"` (statistics) or `"IMF.RES"` (research, for the World Economic
#'   Outlook).
#' @param version Version of the list. `"+"` (the default) is the latest.
#' @return A data frame with columns `code` and `label`.
#' @examples
#' \donttest{
#' try({
#'   countries <- imf_codelist("CL_COUNTRY")
#'   countries[grepl("Korea", countries$label), ]
#'
#'   imf_codelist("CL_WEO_INDICATOR", agency = "IMF.RES")
#' })
#' }
#' @export
imf_codelist <- function(id, agency = "IMF", version = "+") {
  id <- .imf_id(id, "id", "CL_COUNTRY")
  agency <- .imf_id(agency, "agency", "IMF.STA")
  version <- .imf_id(version, "version", "+")
  what <- paste0("list of codes ", id, " from ", agency)
  own <- if (agency == "IMF.STA") "IMF.RES" else "IMF.STA"
  x <- .imf_get_json(sprintf("codelist/%s/%s/%s", agency, id, version), "codelists", what,
                     hint = paste0("Lists belong to one department: try {.code agency = \"", own, "\"}, or see {.help imf_codelist}."))
  codes <- x[[1L]]$codes
  if (length(codes) == 0L) .imf_unreadable(what)
  data.frame(code = .imf_field(codes, "id"), label = .imf_field(codes, "name"))
}
