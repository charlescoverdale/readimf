# The catalogue of data flows, kept for the session.
.imf_env <- new.env(parent = emptyenv())

# Coerce a possibly-NULL JSON scalar to a length-1 character.
.imf_chr <- function(v) if (is.null(v)) NA_character_ else as.character(v)[[1]]

# A structure or metadata resource, as a list.
.imf_get_json <- function(path, what) {
  txt <- .imf_get(paste0("structure/", path), "application/json", what)
  if (is.null(txt)) {
    cli::cli_abort("The IMF has no {what}.", class = "readimf_no_data", call = NULL)
  }
  tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE)$data, error = function(e) {
    cli::cli_abort(c(
      "The IMF's reply to the request for {what} could not be read.",
      i = "The service may be under maintenance. Try again later."
    ), class = "readimf_http_error", call = NULL)
  })
}

# --- Data flow catalogue ----------------------------------------------------

.imf_parse_dataflows <- function(j) {
  fl <- j$dataflows
  data.frame(
    id      = vapply(fl, function(x) .imf_chr(x$id), character(1)),
    name    = vapply(fl, function(x) .imf_chr(x$name), character(1)),
    agency  = vapply(fl, function(x) .imf_chr(x$agencyID), character(1)),
    version = vapply(fl, function(x) .imf_chr(x$version), character(1)),
    stringsAsFactors = FALSE
  )
}

.imf_fetch_dataflows <- function() .imf_parse_dataflows(.imf_get_json("dataflow", "list of data flows"))

#' List the IMF data flow catalogue
#'
#' Return every dataset (data flow) published on the IMF 'SDMX' 3.0 portal:
#' its id, descriptive name, owning agency and version. The catalogue is
#' downloaded once per session; pass `refresh = TRUE` to download it again. If
#' the IMF cannot be reached, you get the copy that came with the package, with a
#' warning, and the next call tries the IMF again.
#'
#' Data flows whose id ends in `_VINTAGE` are the data as they stood in an
#' earlier month.
#'
#' @param refresh Logical. If `TRUE`, download the catalogue again.
#' @return A data frame with columns `id`, `name`, `agency` and `version`.
#' @examples
#' \donttest{
#' try({
#'   flows <- imf_dataflows()
#'   head(flows)
#' })
#' }
#' @export
imf_dataflows <- function(refresh = FALSE) {
  if (!refresh && !is.null(.imf_env$dataflows)) return(.imf_env$dataflows)
  out <- tryCatch(.imf_fetch_dataflows(), error = identity)
  if (inherits(out, "error")) {
    reason <- conditionMessage(out)
    snapshot <- system.file("extdata", "dataflows.rds", package = "readimf")
    if (!nzchar(snapshot)) stop(out)
    cli::cli_warn(c(
      "Using the list of data flows that came with the package, which may be out of date.",
      x = "{reason}"
    ))
    return(readRDS(snapshot))  # not kept: the next call tries again
  }
  .imf_env$dataflows <- out
  out
}

#' Search the IMF data flow catalogue
#'
#' Case-insensitive search over data flow ids and names.
#'
#' @param pattern A regular expression, or plain text. Case does not matter.
#' @return A data frame: the matching rows of [imf_dataflows()].
#' @examples
#' \donttest{
#' try({
#'   imf_search("consumer price")
#'   imf_search("balance of payments")
#' })
#' }
#' @export
imf_search <- function(pattern) {
  if (!is.character(pattern) || length(pattern) != 1L || is.na(pattern)) {
    cli::cli_abort("{.arg pattern} must be one string.")
  }
  catalogue <- imf_dataflows()
  hits <- grepl(pattern, paste(catalogue$id, catalogue$name), ignore.case = TRUE)
  out <- catalogue[hits, , drop = FALSE]
  rownames(out) <- NULL
  out
}

# --- Codelists --------------------------------------------------------------

.imf_parse_codelist <- function(j) {
  codes <- j$codelists[[1]]$codes
  data.frame(
    code  = vapply(codes, function(x) .imf_chr(x$id), character(1)),
    label = vapply(codes, function(x) .imf_chr(x$name), character(1)),
    stringsAsFactors = FALSE
  )
}

#' Fetch an IMF codelist
#'
#' Download a codelist (the valid codes and labels for a dimension), for
#' example the country list or an indicator list, as a tidy data frame.
#'
#' @param id Codelist id, for example `"CL_COUNTRY"` or `"CL_WEO_INDICATOR"`.
#' @param agency Owning agency. Most shared codelists are `"IMF"`; some belong
#'   to a department, for example `"IMF.RES"` for WEO codelists.
#' @param version Codelist version; `"+"` (the default) requests the latest.
#' @return A data frame with columns `code` and `label`.
#' @examples
#' \donttest{
#' try({
#'   imf_codelist("CL_WEO_INDICATOR", agency = "IMF.RES")
#' })
#' }
#' @export
imf_codelist <- function(id, agency = "IMF", version = "+") {
  path <- sprintf("codelist/%s/%s/%s", agency, id, version)
  .imf_parse_codelist(.imf_get_json(path, paste0("codelist ", id, " from ", agency)))
}

#' IMF country codelist
#'
#' The codes and names of every country and area in the IMF's data. Countries have
#' their ISO 3-letter code. Groups such as the world (`G001`) and the euro area
#' (`G163`) have codes that start with G.
#'
#' @return A data frame with columns `code` and `label`.
#' @examples
#' \donttest{
#' try({
#'   imf_countries()
#' })
#' }
#' @export
imf_countries <- function() imf_codelist("CL_COUNTRY", agency = "IMF")

# --- Data structure (dimensions) -------------------------------------------

.imf_agency_for <- function(dataflow) {
  catalogue <- imf_dataflows()
  hit <- catalogue$agency[catalogue$id == dataflow]
  if (length(hit) == 0L) {
    cli::cli_abort(c(
      "Unknown data flow {.val {dataflow}}.",
      "i" = "See {.fn imf_dataflows} or {.fn imf_search}."
    ))
  }
  hit[[1]]
}

#' Inspect the dimensions of a data flow
#'
#' Return the ordered dimensions of a data flow's data structure. This is the
#' order in which values must be supplied when building a key for [imf_data()].
#'
#' @param dataflow Data flow id, for example `"WEO"` or `"CPI"`.
#' @param agency Owning agency. If `NULL` it is looked up from the catalogue.
#' @return A data frame with columns `position` (zero-based) and `dimension`.
#' @examples
#' \donttest{
#' try({
#'   imf_dimensions("WEO")
#' })
#' }
#' @export
imf_dimensions <- function(dataflow, agency = NULL) {
  if (is.null(agency)) agency <- .imf_agency_for(dataflow)
  j <- .imf_get_json(sprintf("dataflow/%s/%s/+?references=datastructure", agency, dataflow),
                     paste0("data flow ", dataflow, " from ", agency))
  dims <- j$dataStructures[[1]]$dataStructureComponents$dimensionList$dimensions
  data.frame(
    position  = seq_along(dims) - 1L,
    dimension = vapply(dims, function(x) .imf_chr(x$id), character(1)),
    stringsAsFactors = FALSE
  )
}

# --- Generic data access ----------------------------------------------------

.imf_year <- function(period) as.integer(substr(as.character(period), 1L, 4L))

#' Fetch data from any IMF data flow
#'
#' The general function behind the ones for particular databases. Give the id of
#' a data flow and a key. [imf_dimensions()] shows the order of the dimensions in
#' a key, and [imf_codelist()] the codes.
#'
#' Codes in a key must be in the IMF's own case, which is nearly always capitals.
#'
#' Values are in single units (dollars or persons, not millions), whatever scale
#' the IMF displays them in. A `reference_period` column is added for index
#' series, because the base year differs between countries.
#'
#' @param dataflow Data flow id, for example `"WEO"` or `"CPI"`.
#' @param key Either a key (for example `"GBR.NGDP_RPCH.A"`), or a list with the
#'   values of each dimension in order (for example
#'   `list(c("GBR", "USA"), "NGDP_RPCH", "A")`). An empty element, or `NULL` in
#'   the list, means every value of that dimension. `NULL` in place of the key
#'   means every series, which is a large download for most data flows.
#' @param agency The IMF department that owns the data flow. If `NULL` it is
#'   looked up.
#' @param version Data flow version; `"+"` (the default) is the latest.
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl`: a data frame with a column for each
#'   dimension, then `period` and `value`, and `reference_period` for index
#'   series. `period` is a whole number for annual data, and text such as
#'   `"2024-Q1"` or `"2024-M01"` otherwise.
#' @examples
#' \donttest{
#' try({
#'   imf_data("WEO", "GBR.NGDP_RPCH.A", start = 2015, end = 2024)
#' })
#' }
#' @export
imf_data <- function(dataflow, key = NULL, agency = NULL, version = "+",
                     start = NULL, end = NULL) {
  years <- .imf_check_years(start, end)
  key <- if (is.null(key)) {
    ""
  } else if (is.list(key)) {
    do.call(.imf_key, unname(key))
  } else if (is.character(key) && length(key) == 1L && !is.na(key)) {
    key
  } else {
    cli::cli_abort(c("{.arg key} must be one string or a list.",
                     i = "For example {.code list(c(\"GBR\", \"USA\"), \"NGDP_RPCH\", \"A\")}."))
  }
  if (is.null(agency)) agency <- .imf_agency_for(dataflow)
  .imf_series(agency, dataflow, key, version, years)
}

# Fetch, tidy, keep the years asked for and label the result.
.imf_series <- function(agency, flow, key, version = "+", years = list(), what = NULL,
                        hint = NULL, vintage = NULL) {
  if (is.null(what)) what <- paste0("data flow ", flow, if (nzchar(key)) paste0(", key ", key))
  out <- .imf_tidy(.imf_fetch(agency, flow, key, version, what, hint))
  source <- attr(out, "imf_url")
  attr(out, "imf_url") <- NULL
  if (length(years) > 0L && "period" %in% names(out)) {
    year <- .imf_year(out$period)
    had <- range(year)
    keep <- year >= max(years$start, -Inf) & year <= min(years$end, Inf)
    if (!any(keep)) {
      .imf_no_data(paste0(what, " in the years you asked for"),
                   paste0("It has data from ", had[1L], " to ", had[2L], "."))
    }
    out <- out[keep, , drop = FALSE]
    rownames(out) <- NULL
  }
  .new_imf_tbl(out, dataflow = flow, agency = agency, source = source, vintage = vintage)
}
