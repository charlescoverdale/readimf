# Live, against figures published elsewhere: a wrong series or unit fails here,
# where a test of shape or plausibility would pass.

live <- function(call) {
  skip_on_cran()
  skip_if_offline()
  call
}
at <- function(x, period, country = NULL) {
  v <- x$value[x$period == period & (is.null(country) | x$country %in% country)]
  expect_length(v, 1L)
  v
}
this_year <- as.integer(format(Sys.Date(), "%Y"))

test_that("WEO: GDP is in dollars, and the forecast runs ahead", {
  x <- live(imf_weo("NGDPD", c("USA", "GBR")))
  expect_equal(at(x, 2019, "USA"), 21.5e12, tolerance = 0.01) # BEA
  expect_gt(max(x$period), this_year)
  all <- live(imf_weo("NGDP_RPCH", start = 2020, end = 2020))
  expect_gt(length(unique(all$country)), 150L)
  expect_equal(at(all, 2020, "USA"), -2.1, tolerance = 0.2) # BEA
})

test_that("WEO: every edition the catalogue lists can be read", {
  flows <- live(imf_search("^WEO_.*VINTAGE$|^WEO_[0-9]{4}_[A-Z]+_VINTAGE"))
  expect_gt(nrow(flows), 0L)
  month <- match(sub("^WEO_[0-9]+_([A-Z]{3}).*", "\\1", flows$id), toupper(month.abb))
  for (v in sprintf("%s-%02d", substr(flows$id, 5, 8), month)) {
    expect_gt(nrow(imf_weo("NGDP_RPCH", "GBR", vintage = v)), 40L)
  }
})

test_that("consumer prices match the statistics offices", {
  x <- live(imf_cpi(c("USA", "DEU", "JPN", "GBR"), "inflation", "A", 2022, 2022))
  expect_equal(round(at(x, 2022, "USA"), 1), 8.0) # BLS
  expect_equal(round(at(x, 2022, "DEU"), 1), 6.9) # Destatis
  expect_equal(round(at(x, 2022, "JPN"), 1), 2.5) # Statistics Bureau
  expect_equal(round(at(x, 2022, "GBR"), 1), 7.9) # ONS, CPIH
  # The level is 100 in the period the IMF says it is.
  y <- live(imf_cpi(c("GBR", "USA", "JPN"), "index", "A"))
  for (k in unique(y$country)) {
    base <- unique(y$reference_period[y$country == k])
    expect_match(base, "^[0-9]{4}A$")
    expect_equal(at(y, as.integer(substr(base, 1, 4)), k), 100, tolerance = 1e-3)
  }
})

test_that("trade is in dollars and both directions are there", {
  # Census Bureau: US goods exports to the UK were USD 76 billion in 2022.
  x <- live(imf_dots("USA", "GBR", "exports", "A", 2022, 2022))
  expect_equal(x$value, 76e9, tolerance = 0.05)
  y <- live(imf_dots("USA", "GBR", "imports", "A", 2022, 2022))
  expect_equal(y$value, 64e9, tolerance = 0.05)
})

test_that("reserve currency shares add up to 100", {
  x <- live(imf_cofer(NULL))
  one <- x[x$fxr_currency != "CI_T", ]
  expect_equal(as.vector(tapply(one$value, one$period, sum)), rep(100, length(unique(one$period))),
               tolerance = 1e-6)
  total <- x[x$fxr_currency == "CI_T", ]
  expect_equal(total$value[total$period >= "2000"], rep(100, sum(total$period >= "2000")))
  expect_equal(at(total, "1999-Q1"), 77.2, tolerance = 0.01)
  expect_gte(max(.imf_year(x$period)), this_year - 1L)
})

test_that("commodity prices match the market", {
  x <- live(imf_commodity("POILBRE", "usd", "A", 2022, 2022))
  expect_equal(x$value, 99, tolerance = 0.03) # EIA, USD 101
  y <- live(imf_commodity(c("PALLFNF", "PNFUEL"), "index", "A", 2016, 2016))
  expect_equal(y$value, c(100, 100), tolerance = 1e-3)
})

test_that("government finance: revenue less spending is the balance", {
  balance <- function(country) {
    r <- live(imf_gfs(country, "revenue", "pct_gdp", start = 2020, end = 2020))
    e <- live(imf_gfs(country, "expenditure", "pct_gdp", start = 2020, end = 2020))
    r$value - e$value
  }
  expect_equal(balance("DEU"), -4.4, tolerance = 0.02) # Destatis
  expect_equal(balance("FRA"), -8.9, tolerance = 0.02) # INSEE
  # The IMF's own balance, which for the UK is not the national one.
  own <- live(imf_data("GFS_SOO", "GBR.S13.BI.GNLB_T.POGDP_PT.A", start = 2020, end = 2020))
  expect_equal(balance("GBR"), own$value, tolerance = 1e-3)
})

test_that("each old IFS code gives the series IFS had", {
  # The last IFS release (August 2025), as archived by DBnomics, June 2025.
  # Reserves were in USD million, the index on 2010 = 100.
  x <- live(imf_ifs("RAFA_USD", "USA", start = 2025, end = 2025))
  expect_equal(at(x, "2025-M06"), 255679.1e6, tolerance = 1e-3)
  x <- live(imf_ifs("RAXG_USD", "USA", start = 2025, end = 2025))
  expect_equal(at(x, "2025-M06"), 244638.1e6, tolerance = 1e-3)
  x <- live(imf_ifs("ENDA_XDC_USD_RATE", c("GBR", "JPN"), "A", 2022, 2022))
  expect_equal(at(x, 2022, "GBR"), 0.8113, tolerance = 1e-3)
  expect_equal(at(x, 2022, "JPN"), 131.498, tolerance = 1e-4)
  x <- live(imf_ifs("ENDE_XDC_USD_RATE", "JPN", "A", 2022, 2022))
  expect_equal(x$value, 132.65, tolerance = 1e-4)
  x <- live(imf_ifs("FPOLM_PA", "USA", start = 2023, end = 2023))
  expect_equal(at(x, "2023-M08"), 5.375) # middle of the Fed's 5.25 to 5.5
  a <- live(imf_ifs("PCPI_PC_CP_A_PT", "USA", "A", 2022, 2022))
  expect_equal(round(a$value, 1), 8.0)
  # The rest are there, for a country that has them.
  for (code in c("PCPI_IX", "FIMM_PA", "FIDR_PA", "FILR_PA", "AIP_IX", "LUR_PT")) {
    expect_gt(nrow(live(imf_ifs(code, "BRA"))), 10L)
  }
})

test_that("keys, codelists and dimensions agree with each other", {
  d <- live(imf_dimensions("CPI"))
  expect_equal(d$dimension, c("COUNTRY", "INDEX_TYPE", "COICOP_1999", "TYPE_OF_TRANSFORMATION", "FREQUENCY"))
  x <- live(imf_data("CPI", list("GBR", "CPI", "_T", "YOY_PCH_PA_PT", "A"), start = 2022, end = 2022))
  expect_equal(x$value, live(imf_cpi("GBR", "inflation", "A", 2022, 2022))$value)
  cc <- live(imf_countries())
  expect_true(all(c("GBR", "USA", "G001") %in% cc$code))
  # Every series at once. An empty key was refused until 0.1.1.
  expect_gt(nrow(live(imf_data("COFER"))), 1000L)
  expect_error(live(imf_data("CPI", "GBR.CPI._T.IX.A.X")), class = "readimf_http_error")
  expect_error(live(imf_codelist("CL_NOPE")), class = "readimf_no_data")
  expect_gt(nrow(live(imf_data("QGFS", list("GBR", "SOO", "S13", "G1_T_XDC", "Q")))), 50L)
})
