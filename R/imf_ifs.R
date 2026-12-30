# The one place for old and new codes. Checked in December 2026: each new code
# against the IMF's label for it, each old one against its label in the last release
# of International Financial Statistics (25 August 2025, archived by DBnomics at
# https://db.nomics.world/IMF/IFS), and the values for one to four countries.
#
# The key goes between the country and the frequency. All are owned by IMF.STA.
# PCPIPCH was never a code of International Financial Statistics (it is from the
# World Economic Outlook), and stays because readimf 0.1.0 offered it.
IFS_CODES <- as.data.frame(matrix(ncol = 5L, byrow = TRUE, c(
  "PCPI_IX", "Consumer price index, all items", "CPI", "CPI._T.IX",
  "Each country has its own base year. It was 2010 = 100 for all.",

  "PCPI_PC_CP_A_PT", "Inflation: consumer prices, per cent change on a year earlier", "CPI", "CPI._T.YOY_PCH_PA_PT", "",

  "PCPIPCH", "The same series. The code is from the World Economic Outlook", "CPI", "CPI._T.YOY_PCH_PA_PT", "",

  "ENDA_XDC_USD_RATE", "Exchange rate, domestic currency per US dollar, average", "ER", "XDC_USD.PA_RT", "",

  "ENDE_XDC_USD_RATE", "Exchange rate, domestic currency per US dollar, end of period", "ER", "XDC_USD.EOP_RT", "",

  "FPOLM_PA", "Central bank policy rate, per cent per annum", "MFS_IR", "MFS166_RT_PT_A_PT", "",

  "FIMM_PA", "Money market rate, per cent per annum", "MFS_IR", "MMRT_RT_PT_A_PT", "",

  "FIDR_PA", "Deposit rate, per cent per annum", "MFS_IR", "MFS135_RT_PT_A_PT", "",

  "FILR_PA", "Lending rate, per cent per annum", "MFS_IR", "MFS162_RT_PT_A_PT", "",

  "RAFA_USD", "Official reserve assets, with gold, US dollars", "IL", "TRGNV_REVS.USD",
  "In dollars. It was in millions.",

  "RAXG_USD", "Reserves without gold, US dollars", "IL", "RXF11_REVS.USD",
  "In dollars. It was in millions.",

  "AIP_IX", "Industrial production index", "PI", "IND.IX",
  "The base year is in the reference_period column.",

  "LUR_PT", "Unemployment rate, per cent", "LS", "U.PT", ""
), dimnames = list(NULL, c("code", "series", "database", "key", "change"))))

# The same as a table for the help page.
.imf_ifs_table <- function() {
  x <- IFS_CODES
  paste(c("| Old code | Series | Database now | Key now | What changed |", "|---|---|---|---|---|",
          sprintf("| `%s` | %s | `%s` | `%s` | %s |", x$code, x$series, x$database, x$key, x$change)),
        collapse = "\n")
}

#' Series by their old IFS codes
#'
#' The IMF ended International Financial Statistics (IFS) as a single database in 2025
#' and spread its series over others, under new codes. `imf_ifs()` takes one of twelve
#' old codes and downloads the series from where it is now.
#'
#' @section The codes it knows:
#' `r .imf_ifs_table()`
#'
#' With the last two columns you can write the same request for [imf_data()], with
#' the country in front and the frequency at the end:
#' `imf_data("ER", "GBR.XDC_USD.PA_RT.M")`.
#'
#' For any other old code, find the database with [imf_search()].
#'
#' @section Good to know:
#' * Gold in `RAFA_USD` is at the value each country gives it in its own accounts. For
#'   gold at the market price, use `imf_data("IL", "USA.TRGMV_REVS.USD.M")`. In November
#'   2026 that made US reserves USD 1,195 billion, not USD 250 billion.
#' * Some series are thin or out of date, above all interest rates, industrial production
#'   and unemployment. In December 2026 the United Kingdom had no interest rates, its
#'   industrial production stopped at November 2023, and its monthly unemployment at
#'   September 2020 (the quarterly and annual figures go on). Look at the last period
#'   before you use one.
#' * The IMF does not say which day of the month `FPOLM_PA` is for. When checked in
#'   December 2026, the figures were the rate at the end of the month for Australia, Brazil,
#'   Canada, Mexico, New Zealand and South Africa. For Israel they were averages over the
#'   month, and so was January 2001 for the United States: 6.02, when the month ended at
#'   5.50.
#' * You get a warning with the name of a country that has no data, and an error if none
#'   has.
#' * `value` is `NA` where the IMF lists a period and gives no figure.
#'
#' @param indicator One old code, for example `"PCPI_IX"`.
#' @param country Country codes of three letters, for example `c("GBR", "USA")`.
#'   `NULL` (the default) returns every country.
#' @param freq `"M"` for months (the default), `"Q"` for quarters or `"A"` for years.
#' @param start,end First and last year to keep.
#' @return A data frame of class `imf_tbl`, with a column for each dimension of the
#'   new database, then `period` and `value`, and `reference_period` for the two
#'   indices. `period` is a whole number for years, and otherwise text such as
#'   `"2024-Q1"` or `"2024-M01"`.
#' @examples
#' \donttest{
#' try({
#'   # Pounds and yen per US dollar, average of the year
#'   imf_ifs("ENDA_XDC_USD_RATE", country = c("GBR", "JPN"), freq = "A", start = 2020)
#' })
#' }
#' @export
imf_ifs <- function(indicator, country = NULL, freq = "M",
                    start = NULL, end = NULL) {
  if (!is.character(indicator) || length(indicator) != 1L || is.na(indicator)) {
    cli::cli_abort("{.arg indicator} must be one old code, such as {.val PCPI_IX}.", call = NULL)
  }
  row <- match(toupper(trimws(indicator)), IFS_CODES$code)
  if (is.na(row)) {
    cli::cli_abort(c(
      "{.arg indicator} {.val {indicator}} is not an old code that this function knows.",
      i = "It knows {.val {IFS_CODES$code}}.",
      i = "For anything else, find the data flow with {.fn imf_search} and use {.fn imf_data}."
    ), call = NULL)
  }
  row <- IFS_CODES[row, ]
  country <- .imf_countries(country)
  freq <- .imf_freq(freq)
  years <- .imf_check_years(start, end)
  out <- .imf_series(
    "IMF.STA", row$database, .imf_key(country, row$key, freq), years,
    what = .imf_what(paste("IFS series", row$code), country, freq),
    hint = paste0("The series is now in data flow ", row$database,
                  ", which does not have every country and frequency."),
    base = endsWith(row$code, "_IX")
  )
  .imf_warn_missing(country, out$country, "country")
  attr(out, "imf_ifs_code") <- row$code
  out
}
