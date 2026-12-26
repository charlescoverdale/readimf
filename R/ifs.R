#' Fetch a legacy IFS series from its new home
#'
#' @description
#' International Financial Statistics (IFS) was retired when the IMF moved to
#' its new data portal. Its content was split across several data flows (consumer
#' prices, exchange rates, monetary statistics and others), and the old series
#' codes stopped working. `imf_ifs()` takes an old code and fetches the same
#' series from where it is now.
#'
#' @details
#' [imf_ifs_map()] lists the codes it knows, where each series is now, and what
#' has changed. Two things to watch:
#'
#' * Reserves are now in dollars. IFS had them in millions.
#' * Index levels have the base each country uses, given in the
#'   `reference_period` column. IFS put every country on 2010 = 100.
#'
#' Not every country has every series, above all for interest rates.
#'
#' @param indicator An IFS code, for example `"PCPI_IX"` (consumer price index)
#'   or `"ENDA_XDC_USD_RATE"` (exchange rate per US dollar).
#' @param country Character vector of ISO 3-letter country codes, for example
#'   `c("GBR", "USA")`, or `NULL` (the default) for every country.
#' @param freq Frequency: `"A"`, `"Q"` or `"M"` (the default).
#' @param start,end Optional first and last year to keep.
#'
#' @return An object of class `imf_tbl` (a data frame). Its `imf_ifs_code`
#'   attribute holds the IFS code.
#'
#' @examples
#' \donttest{
#' try({
#'   # UK consumer price index, once IFS series PCPI_IX
#'   imf_ifs("PCPI_IX", country = "GBR", start = 2015)
#' })
#' }
#' @seealso [imf_ifs_map()], [imf_data()]
#' @export
imf_ifs <- function(indicator, country = NULL, freq = NULL,
                    start = NULL, end = NULL) {
  if (!is.character(indicator) || length(indicator) != 1L || is.na(indicator)) {
    cli::cli_abort("{.arg indicator} must be one IFS code, such as {.val PCPI_IX}.")
  }
  row <- ifs_crosswalk[ifs_crosswalk$ifs_code == toupper(indicator), , drop = FALSE]
  if (nrow(row) == 0L) {
    cli::cli_abort(c(
      "Unknown IFS indicator {.val {indicator}}.",
      i = "{.fn imf_ifs_map} lists the codes this package knows.",
      i = "For anything else, look for the data flow with {.fn imf_search} and use {.fn imf_data}."
    ))
  }
  country <- .imf_codes(country, "country", countries = TRUE)
  freq <- .imf_freq(if (is.null(freq)) row$default_freq else freq)
  years <- .imf_check_years(start, end)
  out <- .imf_series(
    row$agency, row$dataflow, .imf_ifs_build_key(row$key_template, country, freq), years = years,
    what = .imf_what(paste("IFS series", row$ifs_code), country, freq),
    hint = paste0("The series is now in data flow ", row$dataflow,
                  ", which does not have every country and frequency.")
  )
  .imf_warn_missing(country, out$country, "country")
  attr(out, "imf_ifs_code") <- row$ifs_code
  out
}

# Substitute the {country} and {freq} placeholders in a key template.
.imf_ifs_build_key <- function(template, country, freq) {
  country <- if (is.null(country)) "*" else paste(country, collapse = "+")
  k <- gsub("{country}", country, template, fixed = TRUE)
  gsub("{freq}", freq, k, fixed = TRUE)
}

#' Show the IFS migration crosswalk
#'
#' Where each old IFS series that [imf_ifs()] knows is now, and what has changed.
#' Nothing is downloaded.
#'
#' Each series was compared with the last IFS release, as archived by DBnomics,
#' for the United Kingdom, the United States, Brazil and South Africa.
#'
#' @param indicator Optional vector of legacy IFS codes to filter to. With no
#'   argument the whole crosswalk is returned.
#' @return A data frame with columns `ifs_code`, `description`, `agency`,
#'   `dataflow`, `key_template`, `default_freq` and `notes`.
#' @examples
#' imf_ifs_map()
#' imf_ifs_map("PCPI_IX")
#' @seealso [imf_ifs()]
#' @export
imf_ifs_map <- function(indicator = NULL) {
  cw <- ifs_crosswalk
  if (!is.null(indicator)) {
    cw <- cw[cw$ifs_code %in% toupper(indicator), , drop = FALSE]
    if (nrow(cw) == 0L) {
      cli::cli_abort("No IFS mapping found for {.val {indicator}}.")
    }
  }
  rownames(cw) <- NULL
  cw[, c("ifs_code", "description", "agency", "dataflow", "key_template", "default_freq", "notes")]
}
