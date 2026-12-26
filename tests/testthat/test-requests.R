# What the package asks the IMF for, and how it reads the replies. No network.

fake_imf <- function(bodies, status = 200L, headers = list(), env = parent.frame()) {
  seen <- new.env()
  seen$urls <- seen$keys <- character()
  httr2::local_mocked_responses(function(req) {
    seen$urls <- c(seen$urls, utils::URLdecode(req$url))
    body <- bodies[[min(length(seen$urls), length(bodies))]]
    httr2::response(status_code = status, url = req$url, headers = headers,
                    body = if (nzchar(body)) charToRaw(enc2utf8(body)) else raw())
  }, env = env)
  seen
}
key_of <- function(seen, i = 1L) sub(".*/data/dataflow/", "", seen$urls[i])

csv <- function(dims, period, value, ...) {
  d <- data.frame(`STRUCTURE[;]` = "dataflow", STRUCTURE_ID = "IMF:X(1.0.0)", ACTION = "R",
                  dims, TIME_PERIOD = period, OBS_VALUE = value, SCALE = "6", ...,
                  check.names = FALSE)
  con <- textConnection("out", "w", local = TRUE)
  utils::write.csv(d, con, row.names = FALSE, quote = FALSE, na = "")
  close(con)
  paste0(paste(out, collapse = "\n"), "\n")
}
two <- csv(data.frame(COUNTRY = c("USA", "GBR", "GBR"), INDICATOR = "LP", FREQUENCY = "A"),
           c(2021, 2021, 2020), c(300, 60, 59.5))
# What the IMF sends when it has nothing: a full row of empty cells.
nothing <- csv(data.frame(COUNTRY = "", INDICATOR = "", FREQUENCY = ""), "", "", UNIT = "")

test_that("each function asks for one well-defined series", {
  ask <- function(call) {
    seen <- fake_imf(two)
    suppressWarnings(call)
    key_of(seen)
  }
  expect_equal(ask(imf_weo("ngdp_rpch", c("gbr", " USA", "GBR"))), "IMF.RES/WEO/+/GBR+USA.NGDP_RPCH.A")
  expect_equal(ask(imf_weo()), "IMF.RES/WEO/+/*.*.A")
  expect_equal(ask(imf_cpi("GBR")), "IMF.STA/CPI/+/GBR.CPI._T.IX.M")
  expect_equal(ask(imf_cpi(measure = "inflation", freq = "a")), "IMF.STA/CPI/+/*.CPI._T.YOY_PCH_PA_PT.A")
  expect_equal(ask(imf_dots("GBR", c("USA", "FRA"))), "IMF.STA/IMTS/+/GBR.XG_FOB_USD.USA+FRA.M")
  expect_equal(ask(imf_dots("GBR", flow = "imports")), "IMF.STA/IMTS/+/GBR.MG_CIF_USD.*.M")
  # Until 0.1.1 two currencies ran together into one broken key.
  expect_equal(ask(imf_cofer(c("usd", "EUR"))), "IMF.STA/COFER/+/G001.AFXRA.CI_USD+CI_EUR.SHRO_PT.Q")
  expect_equal(ask(imf_cofer("T", "value", freq = "A")), "IMF.STA/COFER/+/G001.AFXRA.CI_T.NV_USD.A")
  expect_equal(ask(imf_commodity(c("POILWTI", "PGOLD"), "usd")), "IMF.RES/PCPS/+/G001.POILWTI+PGOLD.USD.M")
  expect_equal(ask(imf_commodity(measure = "pch_year")), "IMF.RES/PCPS/+/G001.PALLFNF.INDEX_PCHY.M")
  expect_equal(ask(imf_gfs("GBR")), "IMF.STA/GFS_SOO/+/GBR.S13.G1.G1_T.XDC.A")
  expect_equal(ask(imf_gfs("GBR", "expenditure", "pct_gdp", sector = "S1311")),
               "IMF.STA/GFS_SOO/+/GBR.S1311.G2M.G2M_T.POGDP_PT.A")
  expect_equal(ask(imf_ifs("rafa_usd", "USA")), "IMF.STA/IL/+/USA.TRGNV_REVS.USD.M")
  expect_equal(ask(imf_ifs("ENDA_XDC_USD_RATE", c("GBR", "JPN"), freq = "Q")),
               "IMF.STA/ER/+/GBR+JPN.XDC_USD.PA_RT.Q")
  expect_equal(ask(imf_ifs("LUR_PT")), "IMF.STA/LS/+/*.U.PT.M")
  expect_equal(ask(imf_data("X", agency = "IMF")), "IMF/X/+/*")
  expect_equal(ask(imf_data("X", list(c("GBR", "USA"), NULL, "A"), agency = "IMF")), "IMF/X/+/GBR+USA.*.A")
  expect_equal(ask(imf_data("X", "GBR..", agency = "IMF", version = "2.0")), "IMF/X/2.0/GBR.*.*")
})

test_that("the reply becomes dimensions, period and value, in order", {
  fake_imf(two)
  x <- imf_weo("LP", c("USA", "GBR"))
  expect_s3_class(x, c("imf_tbl", "data.frame"), exact = TRUE)
  expect_named(x, c("country", "indicator", "freq", "period", "value"))
  expect_identical(x$country, c("GBR", "GBR", "USA"))
  expect_identical(x$period, c(2020L, 2021L, 2021L))
  expect_identical(x$value, c(59.5, 60, 300))
  expect_match(attr(x, "imf_source"), "IMF.RES/WEO")
})

test_that("codes that look like something else are left alone", {
  # read.csv() turns a column of T into TRUE, and 001 into 1.
  fake_imf(csv(data.frame(SEX = "T", ITEM = "001", COUNTRY = "NA"), "2024-M01", "1e3"))
  x <- imf_data("X", "a", agency = "IMF")
  expect_identical(c(x$sex, x$item, x$country), c("T", "001", "NA"))
  expect_identical(x$period, "2024-M01")
  expect_identical(x$value, 1000)
  # A value that is text is not turned into NA.
  fake_imf(csv(data.frame(COUNTRY = "GBR"), 2024, "see note"))
  expect_identical(imf_data("X", "a", agency = "IMF")$value, "see note")
})

test_that("an index keeps its reference period", {
  fake_imf(csv(data.frame(COUNTRY = c("GBR", "BRA")), 2024, c(132.8, 6952.1),
               REFERENCE_PERIOD = c("2015A", "1993M12")))
  x <- imf_cpi(c("GBR", "BRA"), freq = "A")
  expect_identical(x$reference_period, c("1993M12", "2015A"))
  fake_imf(csv(data.frame(COUNTRY = "GBR"), 2024, 3.3, REFERENCE_PERIOD = NA))
  expect_false("reference_period" %in% names(imf_cpi("GBR", "inflation")))
})

test_that("a reply with nothing in it is an error, not a blank row", {
  for (call in list(quote(imf_weo("NOPE", "GBR")), quote(imf_cpi("XXX")), quote(imf_cofer("XYZ")),
                    quote(imf_commodity("NOPE")), quote(imf_gfs("XXX")), quote(imf_dots("XXX", "YYY")),
                    quote(imf_ifs("FPOLM_PA", "GBR")), quote(imf_data("X", "a", agency = "IMF")))) {
    fake_imf(nothing)
    expect_error(eval(call), "no data for", class = "readimf_no_data")
  }
  fake_imf(nothing)
  expect_error(imf_ifs("FPOLM_PA", "GBR"), "IFS series FPOLM_PA for GBR.*data flow MFS_IR")
  fake_imf("")
  expect_error(imf_cpi("GBR"), class = "readimf_no_data")
  # The blank row also turns up at the end of a full reply.
  tail <- sub("^[^\n]*\n", "", csv(data.frame(COUNTRY = "", INDICATOR = "", FREQUENCY = ""), "", ""))
  fake_imf(paste0(two, tail))
  expect_equal(nrow(imf_weo("LP")), 3L)
})

test_that("what is missing from the reply is named", {
  fake_imf(two)
  expect_warning(imf_weo("LP", c("GBR", "USA", "ZZZ")), "no data here for `country` \"ZZZ\"")
  fake_imf(two)
  expect_warning(imf_weo(c("LP", "NOPE"), c("GBR", "USA")), "`indicator` \"NOPE\"")
  fake_imf(two)
  expect_no_warning(imf_weo("LP"))
})

test_that("years are kept, checked and explained", {
  fake_imf(two)
  expect_equal(imf_weo("LP", start = 2021)$period, c(2021L, 2021L))
  expect_equal(imf_weo("LP", end = "2020")$period, 2020L)
  expect_equal(nrow(imf_weo("LP", start = 2020, end = 2021)), 3L)
  expect_error(imf_weo("LP", start = 2030), "from 2020 to 2021", class = "readimf_no_data")
  fake_imf(csv(data.frame(COUNTRY = "GBR"), c("2019-Q4", "2020-Q1"), 1:2))
  expect_equal(imf_cpi("GBR", freq = "Q", start = 2020)$period, "2020-Q1")
  seen <- fake_imf(two)
  for (bad in list("last year", NA, 20, 2020.5, c(2019, 2020), "2020-01")) {
    expect_error(imf_weo("LP", start = bad), "`start` must be a year")
  }
  expect_error(imf_weo("LP", start = 2021, end = 2020), "after `end`")
  expect_length(seen$urls, 0L)
})

test_that("bad arguments stop before anything is sent", {
  seen <- fake_imf(two)
  expect_error(imf_cpi("GB"), "three letters")
  expect_error(imf_cpi(character()), "must be codes")
  expect_error(imf_cpi(NA_character_), "must be codes")
  expect_error(imf_cpi("United Kingdom"), "must be codes")
  expect_error(imf_cpi("GBR", freq = "D"), "must be one of")
  expect_error(imf_cpi("GBR", measure = "nope"), "should be one of")
  expect_error(imf_cofer(freq = "M"), "must be one of")
  expect_error(imf_gfs("GBR", freq = "Q"), "annual data only")
  expect_error(imf_dots(), "required")
  expect_error(imf_ifs("NOPE", "GBR"), "Unknown IFS indicator")
  expect_error(imf_ifs(c("PCPI_IX", "LUR_PT"), "GBR"), "one IFS code")
  expect_error(imf_data("X", c("GBR", "USA"), agency = "IMF"), "one string or a list")
  expect_error(imf_weo("LP", vintage = "2025"), "year and month")
  expect_error(imf_weo("LP", vintage = "2025-13"), "year and month")
  expect_length(seen$urls, 0L)
})

test_that("each kind of failure says what it is", {
  # The IMF answers 403 with no text for a data flow it does not have.
  fake_imf("", status = 403L)
  expect_error(imf_data("X", "a.b", agency = "IMF"), "HTTP 403.*does not exist", class = "readimf_http_error")
  fake_imf("", status = 429L)
  expect_error(imf_cpi("GBR"), "too many requests", class = "readimf_http_error")
  # httr2 would sleep for the whole hour.
  fake_imf("", status = 503L, headers = list(`Retry-After` = "3600"))
  expect_error(imf_cpi("GBR"), "temporarily unavailable", class = "readimf_http_error")
  fake_imf("<html>Maintenance</html>")
  expect_error(imf_cpi("GBR"), "not a data file", class = "readimf_http_error")
  fake_imf("<html>Maintenance</html>")
  expect_error(imf_codelist("CL_X"), "could not be read", class = "readimf_http_error")
  fake_imf("", status = 204L)
  expect_error(imf_codelist("CL_NOPE"), "no codelist CL_NOPE", class = "readimf_no_data")
  httr2::local_mocked_responses(function(req) stop("Could not resolve host {x}"))
  expect_error(imf_cpi("GBR"), "Could not reach.*Could not resolve host \\{x\\}", class = "readimf_offline_error")
})

test_that("a key is sent if there is one, and not shown", {
  old <- Sys.getenv("IMF_API_KEY", NA)
  on.exit(if (is.na(old)) Sys.unsetenv("IMF_API_KEY") else Sys.setenv(IMF_API_KEY = old))
  Sys.setenv(IMF_API_KEY = "not-a-real-key")
  sent <- NULL
  httr2::local_mocked_responses(function(req) {
    sent <<- req
    httr2::response(body = charToRaw(two))
  })
  imf_weo("LP")
  expect_equal(httr2::req_get_headers(sent, "reveal")$`Ocp-Apim-Subscription-Key`, "not-a-real-key")
  expect_false(any(grepl("not-a-real-key", utils::capture.output(print(sent), type = "output"))))
})
