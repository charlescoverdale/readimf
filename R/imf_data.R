#' Download from any IMF database
#'
#' Give the id of a database ("data flow") and a key that says which series you want.
#' [imf_search()] finds the database, [imf_dimensions()] shows what goes in its key,
#' and [imf_codelist()] gives the codes.
#'
#' Values are in single units (dollars or persons, not millions), whatever scale
#' the IMF displays them in. The `reference_period` column is there for an index,
#' because its base year can differ between countries.
#'
#' `value` is `NA` where the IMF lists a period and gives no figure.
#'
#' @param dataflow Id of a data flow, for example `"WEO"` or `"CPI"`.
#' @param key Which series. One of:
#'   * a list with the codes for each dimension by name, such as
#'     `list(COUNTRY = c("GBR", "USA"), FREQUENCY = "A")`. Every value of a
#'     dimension you leave out is returned;
#'   * a list without names, in the order of [imf_dimensions()], with `NULL` for
#'     every value of a dimension;
#'   * the IMF's own form, such as `"GBR+USA.NGDP_RPCH.A"`, with `*` for every value;
#'   * `NULL` for the whole database, which can be very large.
#'
#'   Codes must be in the IMF's own case, which is nearly always capitals.
#' @param agency The IMF department that owns the data flow. Looked up if `NULL`.
#' @param version Version of the data flow. `"+"` (the default) is the latest.
#' @param start,end First and last year to keep.
#' @return A data frame of class `imf_tbl`, with a column for each dimension, then
#'   `period` and `value`, and `reference_period` for an index. `period` is a whole
#'   number for annual data, and otherwise text such as `"2024-Q1"` or `"2024-M01"`.
#' @examples
#' \donttest{
#' try({
#'   # UK current account, US dollars
#'   imf_data("BOP", list(COUNTRY = "GBR", INDICATOR = "CAB", UNIT = "USD", FREQUENCY = "A"),
#'            start = 2020)
#' })
#' }
#' @export
imf_data <- function(dataflow, key = NULL, agency = NULL, version = "+",
                     start = NULL, end = NULL) {
  years <- .imf_check_years(start, end)
  version <- .imf_id(version, "version", "+")
  .imf_check_key(key)
  flow <- .imf_find_flow(dataflow, agency)
  if (!is.null(names(key))) key <- .imf_in_order(key, flow)
  if (is.list(key)) key <- do.call(.imf_key, unname(lapply(key, as.character)))
  if (is.null(key)) key <- ""
  .imf_series(flow$agency, flow$id, key, years, version = version,
              what = paste0("data flow ", flow$id, if (nzchar(key)) paste0(", key ", key)))
}

.imf_check_key <- function(key) {
  ok <- if (is.list(key)) {
    length(key) > 0L && all(vapply(key, function(p) {
      is.null(p) || (is.atomic(p) && !anyNA(p) && all(grepl("^[A-Za-z0-9_@$*-]*$", p)))
    }, NA))
  } else {
    is.null(key) || (is.character(key) && length(key) == 1L && grepl(IMF_ID, key))
  }
  if (!ok) {
    cli::cli_abort(c(
      "{.arg key} must be a list of codes, or one string of them.",
      i = "For example {.code list(c(\"GBR\", \"USA\"), \"NGDP_RPCH\", \"A\")} or {.val GBR+USA.NGDP_RPCH.A}."
    ), call = NULL)
  }
}

# A list with names, in the order of the data flow's dimensions.
.imf_in_order <- function(key, flow) {
  dims <- imf_dimensions(flow$id, flow$agency)$dimension
  given <- toupper(names(key))
  if (anyDuplicated(given) || !all(given %in% dims)) {
    cli::cli_abort(c("The names in {.arg key} must be dimensions of {flow$id}, once each.",
                     x = "You gave {.val {names(key)}}.",
                     i = "The dimensions are {.val {dims}}."), call = NULL)
  }
  unname(key[match(dims, given)])
}
