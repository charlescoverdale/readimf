# Each function builds one key. The order of the dimensions is that of
# imf_dimensions() for the data flow.

#' Consumer prices
#'
#' Consumer price index or year-on-year inflation, all items, from the IMF `CPI`
#' data flow.
#'
#' For the United Kingdom the IMF uses CPIH, which includes owner occupiers'
#' housing costs, not the headline CPI: 7.9% in 2022 rather than 9.1%.
#'
#' The index has a different base in each country: 2015 = 100 for the United
#' Kingdom and 2010 = 100 for the United States, for example. The
#' `reference_period` column gives it (`"2015A"` is the average of 2015, and
#' `"1993M12"` is December 1993). Levels cannot be compared between countries,
#' but inflation can. There is no US index for October 2025, when a government
#' shutdown stopped the survey, and so no US average for 2025.
#'
#' @param country Character vector of ISO 3-letter country codes, or `NULL` (the
#'   default) for every country.
#' @param measure `"index"` (the all-items index) or `"inflation"` (percent
#'   change on a year earlier).
#' @param freq Frequency: `"M"`, `"Q"` or `"A"`.
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl` (a data frame).
#' @examples
#' \donttest{
#' try({
#'   imf_cpi("GBR", measure = "inflation", start = 2015)
#' })
#' }
#' @seealso [imf_data()], [imf_ifs()]
#' @export
imf_cpi <- function(country = NULL, measure = c("index", "inflation"), freq = "M",
                    start = NULL, end = NULL) {
  measure <- match.arg(measure)
  country <- .imf_codes(country, "country", countries = TRUE)
  freq <- .imf_freq(freq)
  years <- .imf_check_years(start, end)
  code <- switch(measure, index = "IX", inflation = "YOY_PCH_PA_PT")
  out <- .imf_series("IMF.STA", "CPI", .imf_key(country, "CPI", "_T", code, freq), years = years,
                     what = .imf_what("consumer prices", country, freq))
  .imf_warn_missing(country, out$country, "country")
  out
}

#' Bilateral goods trade (Direction of Trade)
#'
#' Goods exports or imports between a reporter and a partner economy, from the
#' IMF `IMTS` data flow (the successor to Direction of Trade Statistics).
#'
#' Values are in US dollars, not millions. What one country reports as exports
#' to another rarely equals what the other reports as imports from it, partly
#' because imports include freight and insurance.
#'
#' @param reporter ISO 3-letter code of the reporting economy, or several.
#' @param partner ISO 3-letter code of the partner economy, or several. `NULL`
#'   (the default) returns every partner, including groups of countries such as
#'   the world (`G001`), so do not add them up.
#' @param flow `"exports"` (goods, free on board) or `"imports"` (goods, with
#'   insurance and freight).
#' @param freq Frequency: `"M"`, `"Q"` or `"A"`.
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl` (a data frame).
#' @examples
#' \donttest{
#' try({
#'   # US goods exports to the UK
#'   imf_dots("USA", "GBR", flow = "exports", start = 2020)
#' })
#' }
#' @seealso [imf_data()]
#' @export
imf_dots <- function(reporter, partner = NULL, flow = c("exports", "imports"),
                     freq = "M", start = NULL, end = NULL) {
  flow <- match.arg(flow)
  if (missing(reporter) || is.null(reporter)) {
    cli::cli_abort("{.arg reporter} is required: every reporter and partner together is too much to download at once.")
  }
  reporter <- .imf_codes(reporter, "reporter", countries = TRUE)
  partner <- .imf_codes(partner, "partner", countries = TRUE)
  freq <- .imf_freq(freq)
  years <- .imf_check_years(start, end)
  code <- switch(flow, exports = "XG_FOB_USD", imports = "MG_CIF_USD")
  out <- .imf_series("IMF.STA", "IMTS", .imf_key(reporter, code, partner, freq), years = years,
                     what = paste0(.imf_what(paste("goods", flow), reporter, freq),
                                   if (!is.null(partner)) paste(", partner", paste(partner, collapse = ", "))))
  .imf_warn_missing(reporter, out$country, "reporter")
  .imf_warn_missing(partner, out$counterpart_country, "partner")
  out
}

#' Currency composition of official foreign exchange reserves (COFER)
#'
#' How much of the world's foreign exchange reserves is held in each currency,
#' from the IMF `COFER` data flow. It covers the world and two country groups,
#' never single countries.
#'
#' Since December 2025 the IMF estimates the currencies of reserves whose
#' holders do not report them. From 2000 the shares are therefore shares of all
#' foreign exchange reserves. Before that they are shares of the reserves whose
#' currency was reported (77% of the total in 1999), so there is a break. In both
#' cases the currencies add up to 100.
#'
#' @param currency Currency code, or several: `"USD"`, `"EUR"`, `"JPY"`,
#'   `"GBP"`, `"CHF"`, `"CNY"` (from 2016), `"AUD"` or `"CAD"` (from 2012),
#'   `"OTHC"` for all other currencies, or `"T"` for the total.
#' @param measure `"share"` (percent) or `"value"` (US dollars, not millions).
#' @param group `"G001"` for the world (the default), `"G110"` for advanced
#'   economies or `"G200"` for emerging and developing economies. The two groups
#'   end in 1999.
#' @param freq Frequency: `"Q"` (from 1999) or `"A"` (from 1995).
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl` (a data frame).
#' @examples
#' \donttest{
#' try({
#'   # Shares of the dollar and the euro
#'   imf_cofer(c("USD", "EUR"), measure = "share", start = 2015)
#' })
#' }
#' @seealso [imf_data()]
#' @export
imf_cofer <- function(currency = "USD", measure = c("share", "value"),
                      group = "G001", freq = "Q", start = NULL, end = NULL) {
  measure <- match.arg(measure)
  currency <- .imf_codes(currency, "currency")
  group <- .imf_codes(group, "group")
  freq <- .imf_freq(freq, c("A", "Q"))
  years <- .imf_check_years(start, end)
  code <- switch(measure, share = "SHRO_PT", value = "NV_USD")
  asked <- if (!is.null(currency)) paste0("CI_", sub("^CI_", "", currency))
  out <- .imf_series("IMF.STA", "COFER", .imf_key(group, "AFXRA", asked, code, freq), years = years,
                     what = .imf_what("reserves by currency", currency, freq))
  .imf_warn_missing(asked, out$fxr_currency, "currency")
  out
}

#' Primary commodity prices
#'
#' Commodity price levels or indices, from the IMF `PCPS` data flow (Primary
#' Commodity Price System). Prices are for the world market, so there is no
#' country.
#'
#' @param indicator A commodity code, or several, for example `"PALLFNF"` (index
#'   of all commodities), `"PNFUEL"` (all but fuel), `"POILWTI"` (WTI crude oil), `"POILBRE"` (Brent) or
#'   `"POILAPSP"` (average of three crudes). `NULL` returns all of them.
#' @param measure `"index"` (2016 = 100), `"usd"` (US dollars, for the price of
#'   one commodity, in the unit it is traded in), `"pch_year"` (percent change on
#'   a year earlier) or `"pch"` (percent change on the previous period).
#' @param freq Frequency: `"M"`, `"Q"` or `"A"`.
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl` (a data frame).
#' @examples
#' \donttest{
#' try({
#'   imf_commodity("POILWTI", measure = "usd", start = 2015)
#' })
#' }
#' @seealso [imf_data()]
#' @export
imf_commodity <- function(indicator = "PALLFNF",
                          measure = c("index", "usd", "pch_year", "pch"),
                          freq = "M", start = NULL, end = NULL) {
  measure <- match.arg(measure)
  indicator <- .imf_codes(indicator, "indicator")
  freq <- .imf_freq(freq)
  years <- .imf_check_years(start, end)
  code <- switch(measure, index = "INDEX", usd = "USD",
                 pch_year = "INDEX_PCHY", pch = "INDEX_PCH")
  out <- .imf_series("IMF.RES", "PCPS", .imf_key("G001", indicator, code, freq), years = years,
                     what = .imf_what("commodity prices", indicator, freq),
                     hint = if (measure == "usd") "Groups of commodities have an index and no dollar price.")
  .imf_warn_missing(indicator, out$indicator, "indicator")
  out
}

#' Government finance statistics
#'
#' Government revenue or expenditure by year, from the IMF `GFS_SOO` data flow
#' (Government Finance Statistics, Statement of Operations).
#'
#' Amounts are in units of domestic currency, not millions. The latest years can
#' be missing where the IMF has no figure yet. The accounts follow the IMF's own
#' manual, so they can differ from national figures and from the World Economic
#' Outlook: UK borrowing in 2020 was 14.9% of GDP here and 12.9% there. Quarterly figures are in another
#' data flow: `imf_data("QGFS", list("GBR", "SOO", "S13", "G1_T_XDC", "Q"))` is
#' quarterly revenue.
#'
#' @param country Character vector of ISO 3-letter country codes, or `NULL` (the
#'   default) for every country.
#' @param indicator `"revenue"` or `"expenditure"`.
#' @param measure `"xdc"` (domestic currency) or `"pct_gdp"` (percent of GDP).
#' @param sector Part of government: `"S13"` (general government, the default)
#'   or `"S1311"` (central government).
#' @param freq Frequency. Only `"A"` (annual) is available.
#' @param start,end Optional first and last year to keep.
#' @return An object of class `imf_tbl` (a data frame).
#' @examples
#' \donttest{
#' try({
#'   imf_gfs("GBR", indicator = "revenue", measure = "pct_gdp")
#' })
#' }
#' @seealso [imf_data()]
#' @export
imf_gfs <- function(country = NULL, indicator = c("revenue", "expenditure"),
                    measure = c("xdc", "pct_gdp"), sector = "S13",
                    freq = "A", start = NULL, end = NULL) {
  indicator <- match.arg(indicator)
  measure <- match.arg(measure)
  country <- .imf_codes(country, "country", countries = TRUE)
  sector <- .imf_codes(sector, "sector")
  if (!identical(toupper(freq), "A")) {
    cli::cli_abort(c("{.fn imf_gfs} has annual data only.",
                     i = "For quarters, use {.code imf_data(\"QGFS\", list(\"GBR\", \"SOO\", \"S13\", \"G1_T_XDC\", \"Q\"))}."))
  }
  years <- .imf_check_years(start, end)
  group <- switch(indicator, revenue = "G1", expenditure = "G2M")
  code <- switch(measure, xdc = "XDC", pct_gdp = "POGDP_PT")
  out <- .imf_series("IMF.STA", "GFS_SOO",
                     .imf_key(country, sector, group, paste0(group, "_T"), code, "A"),
                     years = years, what = .imf_what(paste("government", indicator), country, "A"))
  .imf_warn_missing(country, out$country, "country")
  out
}

# "consumer prices for GBR, USA (monthly)"
.imf_what <- function(name, codes, freq) {
  paste0(name, if (!is.null(codes)) paste(" for", paste(codes, collapse = ", ")),
         " (", switch(freq, A = "annual", Q = "quarterly", M = "monthly"), ")")
}
