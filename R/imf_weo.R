#' Download World Economic Outlook data
#'
#' @description
#' Fetch series from the IMF World Economic Outlook (WEO), its main forecast,
#' published each April and October.
#'
#' @details
#' Annual figures run from 1980 to several years ahead, so the later ones are
#' forecasts. Values are in single units: GDP in dollars rather than the billions
#' of the published tables, and population in persons rather than millions.
#'
#' The IMF's service keeps few past editions. In December 2026 it had October 2025
#' and April 2026. `imf_search("^WEO")` lists them. Older ones are files on the
#' IMF's website.
#'
#' @param indicator Character vector of WEO indicator codes, for example
#'   `"NGDP_RPCH"` (real GDP growth), `"NGDPD"` (GDP in US dollars) or
#'   `"PCPIPCH"` (inflation). `NULL` (the default) returns every indicator.
#'   `imf_codelist("CL_WEO_INDICATOR", agency = "IMF.RES")` lists them.
#' @param country Character vector of ISO 3-letter country codes, for example
#'   `c("GBR", "USA")`. `NULL` (the default) returns every economy, along with
#'   groups such as the world (`G001`).
#' @param start,end Optional first and last year to keep, for example `2000`
#'   and `2024`.
#' @param vintage `"latest"` (the default) for the current edition, or an earlier
#'   one as `"YYYY-MM"`, such as `"2025-10"`.
#'
#' @return An object of class `imf_tbl` (a data frame) with columns `country`,
#'   `indicator`, `freq`, `period` and `value`.
#'
#' @examples
#' \donttest{
#' try({
#'   imf_weo("NGDP_RPCH", country = c("GBR", "USA"), start = 2015, end = 2024)
#' })
#' }
#' @export
imf_weo <- function(indicator = NULL, country = NULL,
                    start = NULL, end = NULL, vintage = "latest") {
  country <- .imf_codes(country, "country", countries = TRUE)
  indicator <- .imf_codes(indicator, "indicator")
  years <- .imf_check_years(start, end)
  flow <- .imf_weo_flow(vintage)
  what <- paste0("World Economic Outlook ",
                 if (is.null(indicator)) "series" else paste(indicator, collapse = ", "),
                 if (!is.null(country)) paste(" for", paste(country, collapse = ", ")))
  out <- .imf_series("IMF.RES", flow, .imf_key(country, indicator, "A"), years = years,
                     what = what, vintage = if (is.null(vintage)) "latest" else vintage)
  .imf_warn_missing(country, out$country, "country")
  .imf_warn_missing(indicator, out$indicator, "indicator")
  out
}

# The data flow of an edition, such as WEO_2025_OCT_VINTAGE.
.imf_weo_flow <- function(vintage = "latest") {
  if (is.null(vintage) || identical(vintage, "latest")) return("WEO")
  if (!is.character(vintage) || length(vintage) != 1L ||
      !grepl("^[0-9]{4}-(0[1-9]|1[0-2])$", vintage)) {
    cli::cli_abort(c(
      "{.arg vintage} must be {.val latest} or a year and month such as {.val 2025-10}.",
      x = "You supplied {.val {vintage}}."
    ), call = NULL)
  }
  part <- function(from, to) as.integer(substr(vintage, from, to))
  flow <- sprintf("WEO_%d_%s_VINTAGE", part(1L, 4L), toupper(month.abb[part(6L, 7L)]))
  ids <- imf_dataflows()$id
  if (!flow %in% ids) {
    have <- regmatches(ids, regexec("^WEO_([0-9]{4})_([A-Z]{3})[A-Z]*_VINTAGE$", ids))
    have <- vapply(have[lengths(have) == 3L], function(m) {
      sprintf("%s-%02d", m[2L], match(m[3L], toupper(month.abb)))
    }, character(1))
    cli::cli_abort(c(
      "The IMF's service does not have the {vintage} World Economic Outlook.",
      i = "It has {.val {sort(have)}}, and {.val latest} for the current edition.",
      i = "Older editions are files on the IMF's website."
    ), class = "readimf_no_data", call = NULL)
  }
  flow
}
