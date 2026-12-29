#' Consumer prices
#'
#' The consumer price index, or inflation (the change on a year earlier), for all
#' items, from the IMF's `CPI` database.
#'
#' @section The United Kingdom:
#' The IMF's series is CPIH, which includes the housing costs of owner occupiers. It
#' is not the CPI that the Bank of England targets. Inflation in 2022 was 7.9 per cent
#' on the first and 9.1 per cent on the second. CPIH starts in 1988. The figures for
#' earlier years are those of the older Retail Prices Index.
#'
#' @section Comparing countries:
#' Compare inflation, not the index. The index is 100 in a different period in each
#' country: the average of 2015 in the United Kingdom, for example, and of 2010 in the
#' United States. The `reference_period` column gives it: `"2015A"` is the average of
#' 2015, and `"1993M12"` is December 1993.
#'
#' `value` is `NA` where the IMF lists a period and gives no figure. For about half of
#' the countries the index has such rows from 1900 until their figures start. A period
#' can also be missing altogether: the United States has no row for October 2025, when a
#' government shutdown stopped the survey, and so none for the year 2025.
#'
#' @param country Country codes of three letters, for example `c("GBR", "USA")`.
#'   `NULL` (the default) returns every country.
#' @param measure `"index"` or `"inflation"` (per cent).
#' @param freq `"M"` for months (the default), `"Q"` for quarters or `"A"` for years.
#' @param start,end First and last year to keep.
#' @return A data frame of class `imf_tbl` with columns `country`, `index_type`,
#'   `coicop_1999`, `type_of_transformation`, `freq`, `period` and `value`, and
#'   `reference_period` if `measure = "index"`. `period` is a whole number for years,
#'   and otherwise text such as `"2024-Q1"` or `"2024-M01"`.
#' @examples
#' \donttest{
#' try({
#'   imf_cpi(c("GBR", "JPN"), measure = "inflation", freq = "A", start = 2020)
#' })
#' }
#' @export
imf_cpi <- function(country = NULL, measure = c("index", "inflation"), freq = "M",
                    start = NULL, end = NULL) {
  country <- .imf_countries(country)
  measure <- .imf_choice(measure, "measure", c("index", "inflation"))
  freq <- .imf_freq(freq)
  years <- .imf_check_years(start, end)
  code <- if (measure == "index") "IX" else "YOY_PCH_PA_PT"
  out <- .imf_series("IMF.STA", "CPI", .imf_key(country, "CPI", "_T", code, freq), years,
                     what = .imf_what("consumer prices", country, freq), base = measure == "index")
  .imf_warn_missing(country, out$country, "country")
  out
}
