#' World Economic Outlook
#'
#' The IMF's main forecasts: growth, inflation, public finances and more for about
#' 200 economies, published twice a year, usually in April and October.
#'
#' @section Which years are forecasts:
#' For each country and indicator the IMF gives the last year with official
#' statistics. The years after it are the estimates and forecasts of its staff, and
#' have `forecast = TRUE`. That can start years in the past: for some countries the
#' official figures are old. `forecast` is `NA` where it cannot be told:
#'
#' * groups of countries, except the euro area, and indicators of purchasing power
#'   parity (`PPP...`), for which the IMF gives no last year. Nor does it for the odd
#'   series of one country, such as the population of Guinea;
#' * one year for countries that report by fiscal year, such as India. If the last
#'   official year is 2025/26, then 2026 is `NA`, because the IMF puts some countries'
#'   fiscal years under the first calendar year and others' under the second.
#'
#' @section Units:
#' Values are in single units: GDP is in dollars, not the billions of the published
#' tables, and population in persons. For growth and other rates, 1.2 means 1.2 per cent.
#'
#' @section Editions:
#' The printed result says which edition it is, and so does `attr(x, "imf_vintage")`. It
#' comes from the date of publication in the IMF's reply.
#'
#' The IMF's service keeps few past editions: in December 2026 it had those of October 2025
#' and April 2026. `imf_search("^WEO")` lists them. Save a copy of an edition if you
#' may want to compare later.
#'
#' @param indicator Codes of indicators, for example `"NGDP_RPCH"` (growth in real
#'   GDP), `"NGDPD"` (GDP in US dollars) or `"PCPIPCH"` (inflation). `NULL` (the
#'   default) returns all of them. `imf_codelist("CL_WEO_INDICATOR", agency =
#'   "IMF.RES")` lists them.
#' @param country Country codes of three letters, for example `c("GBR", "USA")`.
#'   `NULL` (the default) returns every economy, and groups such as the world
#'   (`"G001"`).
#' @param start,end First and last year to keep.
#' @param vintage `"latest"` (the default) for the present edition, or an edition by its
#'   year and month, such as `"2025-10"`.
#' @return A data frame of class `imf_tbl` with columns `country`, `indicator`,
#'   `freq` (always `"A"`), `period` (the year), `value` and `forecast`.
#' @examples
#' \donttest{
#' try({
#'   imf_weo("NGDP_RPCH", country = c("GBR", "USA"), start = 2024, end = 2028)
#' })
#' }
#' @export
imf_weo <- function(indicator = NULL, country = NULL,
                    start = NULL, end = NULL, vintage = "latest") {
  indicator <- .imf_codes(indicator, "indicator", "NGDP_RPCH")
  country <- .imf_countries(country)
  years <- .imf_check_years(start, end)
  flow <- .imf_weo_flow(vintage)
  what <- paste0("World Economic Outlook ",
                 if (is.null(indicator)) "series" else paste(indicator, collapse = ", "),
                 if (!is.null(country)) paste(" for", paste(country, collapse = ", ")))
  # The IMF leaves its marker of the last official year out of the reply when the
  # key names several series in full, so ask for every frequency. There is only "A".
  out <- .imf_series("IMF.RES", flow, .imf_key(country, indicator, "*"), years, what,
                     hint = "{.code imf_codelist(\"CL_WEO_INDICATOR\", agency = \"IMF.RES\")} lists the indicators.",
                     query = "?attributes=LATEST_ACTUAL_ANNUAL_DATA,PUBLICATION_DATE",
                     vintage = if (flow == "WEO") "latest" else vintage)
  if (flow == "WEO") .imf_check_edition(vintage, attr(out, "imf_vintage"))
  if (!all(out$freq == "A")) .imf_unreadable(what)
  .imf_warn_missing(country, out$country, "country")
  .imf_warn_missing(indicator, out$indicator, "indicator")

  marker <- if (is.null(out$latest_actual)) NA_character_ else out$latest_actual
  out$latest_actual <- NULL
  out$forecast <- .imf_forecast(out$period, marker)
  marked <- nchar(out$country) == 3L & !startsWith(out$indicator, "PPP")
  if (any(marked) && all(is.na(marker[marked]))) {
    cli::cli_warn(c("The IMF's reply does not say which years are forecasts, so {.field forecast} is NA.",
                    i = "Please report it at {.url {IMF_ISSUES}}."), call = NULL)
  }
  out
}

# TRUE for years after the last with official statistics. The IMF writes that year
# as "2025" or, for a fiscal year, "FY2024/25".
.imf_forecast <- function(year, marker) {
  fiscal <- grepl("^FY[0-9]{4}/[0-9]{2}$", marker)
  marker[!fiscal & !grepl("^[0-9]{4}$", marker)] <- NA
  last <- as.integer(sub("^FY([0-9]{4}).*", "\\1", marker))
  ifelse(fiscal & year == last + 1L, NA, year > last)
}

# The data flow of an edition, such as WEO_2025_OCT_VINTAGE.
.imf_weo_flow <- function(vintage) {
  if (is.null(vintage) || identical(vintage, "latest")) return("WEO")
  if (!is.character(vintage) || length(vintage) != 1L ||
      !grepl("^[0-9]{4}-(0[1-9]|1[0-2])$", vintage)) {
    cli::cli_abort("{.arg vintage} must be {.val latest} or a year and month such as {.val 2025-10}.",
                   call = NULL)
  }
  past <- .imf_past_editions()
  if (vintage %in% names(past)) return(past[[vintage]])
  # The present edition is not in the list under its date. Its reply gives the date.
  # It is newer than every one in the list, so an older date needs no download.
  if (any(vintage < names(past))) .imf_no_edition(vintage, "latest")
  "WEO"
}

# The data flows of the past editions, named by year and month.
.imf_past_editions <- function() {
  ids <- grep("^WEO_[0-9]{4}_[A-Z]{3}_VINTAGE$", imf_dataflows()$id, value = TRUE)
  names(ids) <- sprintf("%s-%02d", substr(ids, 5L, 8L), match(substr(ids, 10L, 12L), toupper(month.abb)))
  ids
}

# Is the present edition the one that was asked for?
.imf_check_edition <- function(vintage, edition) {
  if (is.null(vintage) || vintage %in% c("latest", edition)) return(invisible())
  .imf_no_edition(vintage, edition)
}

.imf_no_edition <- function(vintage, edition) {
  cli::cli_abort(c(
    "The IMF's service does not have the {vintage} World Economic Outlook.",
    i = "It has {.val {sort(names(.imf_past_editions()))}}, and {.val latest}{if (edition != 'latest') paste0(', which is ', edition)}.",
    i = "Older editions are files on the IMF's website."
  ), class = "readimf_no_data", call = NULL)
}
