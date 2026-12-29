test_that("bad arguments stop before anything is asked of the IMF", {
  local_session()
  seen <- local_imf(fixture("cpi.csv"))
  for (f in list(imf_cpi, function(x) imf_weo("LP", x), function(x) imf_ifs("PCPI_IX", x))) {
    expect_error(f("GB"), "`country` takes codes of three letters")
    for (bad in list(character(), NA_character_, "", "United Kingdom", 826, NA)) {
      expect_error(f(bad), "`country` must be codes such as")
    }
  }
  for (bad in list("last year", NA, 20, 2020.5, 2019:2020, "2020-01", "", list(), mean)) {
    expect_error(imf_cpi("GBR", start = bad), "`start` must be a year")
  }
  expect_error(imf_cpi("GBR", start = 2021, end = 2020), "after `end`")
  for (bad in list("D", NA, NULL, c("A", "M"), 1)) {
    expect_error(imf_cpi("GBR", freq = bad), "`freq` must be one of")
    expect_error(imf_cpi("GBR", bad), "`measure` must be one of")
  }
  expect_error(imf_weo(NA), "`indicator` must be codes")
  for (bad in list("2025", "2025-13", 2025, NA, c("2025-10", "2026-04"))) {
    expect_error(imf_weo("LP", vintage = bad), "`vintage` must be .*year and month")
  }
  expect_error(imf_ifs("NOPE"), "\"NOPE\" is not an old code.*PCPI_IX")
  for (bad in list(c("PCPI_IX", "LUR_PT"), NA, NULL, 1)) expect_error(imf_ifs(bad), "`indicator` must be one old code")
  for (bad in list(c("GBR", "USA"), NA, "", 1, list(), list("GBR", NA), list("United Kingdom"), "GBR/x", list(mean))) {
    expect_error(imf_data("X", bad, agency = "IMF"), "`key` must be a list of codes")
  }
  for (bad in list(NULL, NA, "", "a b", "a/b", c("WEO", "CPI"), 1)) {
    expect_error(imf_data(bad), "`dataflow` must be one id")
    expect_error(imf_dimensions(bad), "`dataflow` must be one id")
    expect_error(imf_codelist(bad), "`id` must be one id")
    expect_error(imf_codelist("CL_X", bad), "`agency` must be one id")
  }
  for (bad in list(NULL, NA, "", c("a", "b"), 1)) expect_error(imf_search(bad), "`pattern` must be one word")
  expect_error(imf_search("(GDP"), "not a valid regular expression")
  expect_error(imf_dataflows(NA), "`refresh` must be TRUE or FALSE")
  expect_error(print(.new_imf_tbl(data.frame(period = 1), "X", "IMF"), n = "all"), "`n` must be one number")
  expect_length(seen$urls, 0L)
})
