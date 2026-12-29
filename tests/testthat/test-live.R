# The IMF's service itself: do the databases, codes and marker still work?
# Run with LIVE_CHECKS=true. GitHub does so every week.

at <- function(x, period, country) x$value[x$period == period & x$country == country]
this_year <- as.integer(format(Sys.Date(), "%Y"))
months_old <- function(period) {
  last <- max(period)
  12 * (this_year - as.integer(substr(last, 1, 4))) + as.integer(format(Sys.Date(), "%m")) - as.integer(substr(last, 7, 8))
}

test_that("imf_weo(): GDP is in dollars, and forecasts are marked", {
  skip_if(Sys.getenv("LIVE_CHECKS") != "true")
  x <- expect_no_warning(imf_weo("NGDPD", c("USA", "GBR", "G001")))
  expect_equal(at(x, 2019, "USA"), 21.5e12, tolerance = 0.01) # Bureau of Economic Analysis
  expect_gte(max(x$period), this_year + 3L)
  uk <- x[x$country == "GBR", ]
  expect_false(anyNA(uk$forecast))
  expect_gte(max(uk$period[!uk$forecast]), this_year - 2L)
  expect_lte(max(uk$period[!uk$forecast]), this_year)
  edition <- attr(x, "imf_vintage")
  expect_match(edition, "^20[0-9]{2}-(0[1-9]|1[0-2])$")
  expect_equal(attr(imf_weo("NGDPD", "GBR", vintage = edition), "imf_vintage"), edition)
  # Every past edition the IMF lists can be read, and has the marker.
  ids <- imf_search("^WEO_[0-9]{4}_[A-Z]{3}_VINTAGE")$id
  expect_gt(length(ids), 0L)
  for (v in sprintf("%s-%02d", substr(ids, 5, 8), match(substr(ids, 10, 12), toupper(month.abb)))) {
    old <- expect_no_warning(imf_weo("NGDP_RPCH", "GBR", vintage = v))
    expect_setequal(old$forecast, c(FALSE, TRUE))
  }
})

test_that("imf_cpi(): inflation is what the statistics offices published", {
  skip_if(Sys.getenv("LIVE_CHECKS") != "true")
  x <- imf_cpi(c("USA", "DEU", "GBR"), "inflation", "A", 2022, 2022)
  expect_equal(round(at(x, 2022, "USA"), 1), 8.0) # Bureau of Labor Statistics
  expect_equal(round(at(x, 2022, "DEU"), 1), 6.9) # Destatis
  expect_equal(round(at(x, 2022, "GBR"), 1), 7.9) # Office for National Statistics, CPIH
  y <- imf_cpi("GBR")
  expect_lte(months_old(y$period), 4)
  expect_equal(unique(y$reference_period), "2015A")
})

test_that("imf_ifs(): each old code gives the series it used to", {
  skip_if(Sys.getenv("LIVE_CHECKS") != "true")
  # June 2025 in the last release of International Financial Statistics, as archived
  # by DBnomics. Reserves were in USD million.
  x <- imf_ifs("RAFA_USD", "USA", start = 2025, end = 2025)
  expect_equal(at(x, "2025-M06", "USA"), 255679.1e6, tolerance = 1e-3)
  x <- imf_ifs("RAXG_USD", "USA", start = 2025, end = 2025)
  expect_equal(at(x, "2025-M06", "USA"), 244638.1e6, tolerance = 1e-3)
  x <- imf_ifs("ENDA_XDC_USD_RATE", "JPN", "A", 2022, 2022)
  expect_equal(x$value, 131.498, tolerance = 1e-4)
  x <- imf_ifs("ENDE_XDC_USD_RATE", "JPN", "A", 2022, 2022)
  expect_equal(x$value, 132.65, tolerance = 1e-4)
  x <- imf_ifs("FPOLM_PA", "USA", start = 2023, end = 2023)
  expect_equal(at(x, "2023-M08", "USA"), 5.375) # middle of the Federal Reserve's 5.25 to 5.5
  # The other codes, for a country that keeps the series up to date
  current <- c(PCPI_IX = "GBR", PCPI_PC_CP_A_PT = "GBR", FIMM_PA = "KOR", FIDR_PA = "KOR",
               FILR_PA = "KOR", AIP_IX = "USA", LUR_PT = "USA")
  for (code in names(current)) {
    x <- imf_ifs(code, current[[code]])
    expect_lte(months_old(x$period[!is.na(x$value)]), 9)
  }
})

test_that("imf_data() and the lists agree with each other", {
  skip_if(Sys.getenv("LIVE_CHECKS") != "true")
  expect_gt(nrow(imf_dataflows()), 150L)
  expect_equal(imf_dimensions("CPI")$dimension,
               c("COUNTRY", "INDEX_TYPE", "COICOP_1999", "TYPE_OF_TRANSFORMATION", "FREQUENCY"))
  x <- imf_data("CPI", list(FREQUENCY = "A", COUNTRY = "GBR", COICOP_1999 = "_T",
                            TYPE_OF_TRANSFORMATION = "YOY_PCH_PA_PT", INDEX_TYPE = "CPI"), start = 2022, end = 2022)
  expect_equal(round(x$value, 1), 7.9)
  codes <- imf_codelist("CL_COUNTRY")
  expect_true(all(c("GBR", "USA", "G001") %in% codes$code))
  expect_true("NGDP_RPCH" %in% imf_codelist("CL_WEO_INDICATOR", "IMF.RES")$code)
  # How the IMF answers bad requests, which the error messages depend on.
  expect_error(imf_data("CPI", "GBR.CPI._T.IX.A.X"), class = "readimf_http_error")
  expect_error(imf_cpi("XXX"), class = "readimf_no_data")
  expect_error(imf_codelist("CL_NOPE"), class = "readimf_no_data")
})
