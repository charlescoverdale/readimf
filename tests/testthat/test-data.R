# What the four functions that return data ask for, and how they read the reply

test_that("each function asks for the right series", {
  key <- function(call, reply = "cpi.csv") {
    seen <- local_imf(fixture(reply))
    suppressWarnings(call)
    sub(".*/data/dataflow/", "", seen$urls)
  }
  marker <- "?attributes=LATEST_ACTUAL_ANNUAL_DATA,PUBLICATION_DATE"
  expect_equal(key(imf_weo("ngdp_rpch", c("gbr", " USA", "GBR")), "weo.csv"),
               paste0("IMF.RES/WEO/+/GBR+USA.NGDP_RPCH.*", marker))
  expect_equal(key(imf_weo(), "weo.csv"), paste0("IMF.RES/WEO/+/*.*.*", marker))
  expect_equal(key(imf_cpi("GBR")), "IMF.STA/CPI/+/GBR.CPI._T.IX.M")
  expect_equal(key(imf_cpi(measure = "inflation", freq = "a")), "IMF.STA/CPI/+/*.CPI._T.YOY_PCH_PA_PT.A")
  # Gold is in RAFA_USD and not in RAXG_USD. Version 0.1.1 had it the wrong way round.
  expect_equal(key(imf_ifs("rafa_usd", "USA")), "IMF.STA/IL/+/USA.TRGNV_REVS.USD.M")
  expect_equal(key(imf_ifs("RAXG_USD", freq = "Q")), "IMF.STA/IL/+/*.RXF11_REVS.USD.Q")
  expect_equal(key(imf_data("X", agency = "IMF")), "IMF/X/+/*")
  expect_equal(key(imf_data("X", list(c("GBR", "USA"), NULL, "A"), agency = "IMF")), "IMF/X/+/GBR+USA.*.A")
  expect_equal(key(imf_data("X", "GBR..", agency = "IMF", version = "2.0")), "IMF/X/2.0/GBR.*.*")
})

test_that("a key with names is put in the database's own order", {
  local_session()
  seen <- local_imf(list("structure/dataflow/IMF.STA/X" = dimensions(c("COUNTRY", "INDICATOR", "FREQUENCY")),
                         "structure/dataflow" = flows("X"), "data/" = fixture("cpi.csv")))
  imf_data("x", list(FREQUENCY = "A", country = c("GBR", "BRA")))
  expect_match(tail(seen$urls, 1), "IMF.STA/X/+/GBR+BRA.*.A", fixed = TRUE)
  expect_error(imf_data("X", list(COUNTRY = "GBR", FREQ = "A")), "\"FREQ\".*dimensions are.*\"FREQUENCY\"")
  expect_error(imf_data("X", list(COUNTRY = "GBR", "A")), "must be dimensions of X")
  expect_error(imf_data("Y"), "no data flow \"Y\"", class = "readimf_no_data")
})

test_that("forecasts start after the last official year the IMF gives", {
  local_imf(fixture("weo.csv"))
  x <- imf_weo(start = 2025)
  expect_s3_class(x, c("imf_tbl", "data.frame"), exact = TRUE)
  expect_named(x, c("country", "indicator", "freq", "period", "value", "forecast"))
  at <- function(country, year, indicator = "NGDP_RPCH") x$forecast[x$country == country & x$period == year & x$indicator == indicator]
  expect_equal(c(at("GBR", 2025), at("GBR", 2026)), c(FALSE, TRUE))
  # India's last official year is FY2025/26: 2026 could be either.
  expect_equal(c(at("IND", 2025), at("IND", 2026), at("IND", 2027)), c(FALSE, NA, TRUE))
  expect_equal(c(at("G001", 2026), at("GBR", 2025, "PPPSH")), c(NA, NA))
  # The made-up figures of the fixture, read off the file by hand.
  expect_equal(x$value[x$country == "GBR" & x$indicator == "NGDP_RPCH"], c(1.5, 2.25))
  expect_equal(.imf_forecast(2024:2026, "Not applicable"), c(NA, NA, NA))

  # If the IMF stops sending the marker, say so.
  local_imf(gsub(",(FY)?20[0-9/]+(\n|$)", ",\\2", fixture("weo.csv")))
  expect_warning(x <- imf_weo("NGDP_RPCH"), "does not say which years are forecasts")
  expect_true(all(is.na(x$forecast)))
})

test_that("an index keeps its reference period, and inflation has none", {
  local_imf(fixture("cpi.csv"))
  x <- imf_cpi(c("GBR", "BRA"), freq = "A")
  expect_equal(x$country, c("BRA", "BRA", "GBR", "GBR"))
  expect_identical(x$period, c(2023L, 2024L, 2023L, 2024L))
  expect_equal(x$value, c(5000, 5250.5, 120, 126.25))
  expect_equal(x$reference_period, c("1993M12", "1993M12", "2015A", "2015A"))
  expect_false("reference_period" %in% names(imf_cpi(c("GBR", "BRA"), "inflation", "A")))
  # Also when the IMF leaves it empty.
  local_imf(gsub("2015A|1993M12", "", fixture("cpi.csv")))
  expect_identical(imf_ifs("PCPI_IX", freq = "A")$reference_period, rep(NA_character_, 4))
})

test_that("codes and values that look like something else are left alone", {
  # read.csv() turns a column of T into TRUE, and 001 into 1.
  head <- "STRUCTURE[;],STRUCTURE_ID,ACTION,SEX,ITEM,COUNTRY,TIME_PERIOD,OBS_VALUE\n"
  local_imf(paste0(head, "dataflow,X,R,T,001,NA,2024-M01,1e3\n"))
  x <- imf_data("X", "a", agency = "IMF")
  expect_identical(c(x$sex, x$item, x$country, x$period), c("T", "001", "NA", "2024-M01"))
  expect_identical(x$value, 1000)
  local_imf(paste0(head, "dataflow,X,R,T,001,NA,2024,see note\n"))
  expect_identical(imf_data("X", "a", agency = "IMF")$value, "see note")
})

test_that("units are kept if the IMF sends them, and a multiplier if there is one", {
  head <- "STRUCTURE[;],STRUCTURE_ID,ACTION,COUNTRY,TIME_PERIOD,OBS_VALUE,SCALE,UNIT,UNIT_MULT\n"
  ask <- function(rows) {
    local_imf(paste0(head, rows))
    imf_data("X", "a", agency = "IMF")
  }
  x <- ask("dataflow,X,R,USA,2025,202518,,USD,6\n")
  expect_equal(x$value, 202518)
  expect_equal(x[c("unit", "unit_mult")], data.frame(unit = "USD", unit_mult = 6), ignore_attr = TRUE)
  # SCALE is how the IMF displays a figure. GDP in dollars has SCALE 9.
  expect_named(ask("dataflow,X,R,USA,2025,3e13,9,,0\n"), c("country", "period", "value"))
  expect_named(ask("dataflow,X,R,USA,2025,3,0,PT,\n"), c("country", "period", "value", "unit"))
  # A unit that is part of the key is there already
  local_imf("STRUCTURE[;],STRUCTURE_ID,ACTION,COUNTRY,UNIT,TIME_PERIOD,OBS_VALUE\ndataflow,X,R,USA,USD,2025,3\n")
  expect_named(imf_data("X", "a", agency = "IMF"), c("country", "unit", "period", "value"))
})

test_that("years are kept, and an empty range is an error", {
  local_imf(fixture("cpi.csv"))
  expect_equal(imf_cpi("GBR", freq = "A", start = "2024")$period, c(2024L, 2024L)) |> suppressWarnings()
  expect_error(imf_cpi(start = 2030), "from 2023 to 2024", class = "readimf_no_data")
})

test_that("what is missing from the reply is named", {
  local_imf(fixture("cpi.csv"))
  expect_warning(imf_cpi(c("GBR", "BRA", "ZZZ")), "no data here for `country` \"ZZZ\"")
  local_imf(fixture("weo.csv"))
  expect_warning(imf_weo(c("NGDP_RPCH", "PPPSH", "NOPE")), "`indicator` \"NOPE\"")
})

test_that("a table prints its source, also after subsetting", {
  local_imf(fixture("cpi.csv"))
  x <- imf_cpi(freq = "A")
  out <- function(x) paste(cli::ansi_strip(cli::cli_fmt(utils::capture.output(print(x)))), collapse = " ")
  expect_match(out(x), "IMF.STA/CPI.*4 rows, 2 countries or groups, 2023 to 2024")
  expect_match(out(x[0, ]), "0 rows")
})
