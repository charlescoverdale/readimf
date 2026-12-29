# The list of data flows, codes and dimensions

test_that("the list is downloaded once, and again on request", {
  local_session()
  seen <- local_imf(flows(c("WEO", "CPI"), c("World Economic Outlook", "Consumer Price Index (CPI)")))
  expect_named(imf_dataflows(), c("id", "name", "agency", "version"))
  expect_equal(imf_search("PRICE INDEX")$id, "CPI")
  expect_equal(imf_search("\\(cpi\\)")$id, "CPI")
  expect_equal(dim(imf_search("nothing like it")), c(0L, 4L))
  expect_length(seen$urls, 1L)
  imf_dataflows(refresh = TRUE)
  expect_length(seen$urls, 2L)
})

test_that("codes and dimensions are read, with NA for a missing label", {
  local_imf('{"data":{"codelists":[{"codes":[{"id":"GBR","name":"United Kingdom"},{"id":"X"}]}]}}')
  expect_equal(imf_codelist("CL_COUNTRY"), data.frame(code = c("GBR", "X"), label = c("United Kingdom", NA)))
  local_imf(dimensions(c("COUNTRY", "FREQUENCY")))
  expect_equal(imf_dimensions("WEO", agency = "IMF.RES"),
               data.frame(position = 0:1, dimension = c("COUNTRY", "FREQUENCY")))
})

test_that("an edition the IMF does not have is an error that lists the others", {
  local_session()
  local_imf(flows(c("WEO", "WEO_2026_APR_VINTAGE", "WEO_2025_OCT_VINTAGE", "CPI_2026_MAY_VINTAGE")))
  expect_equal(.imf_weo_flow("2025-10"), "WEO_2025_OCT_VINTAGE")
  expect_error(imf_weo("LP", vintage = "2020-04"), "2025-10.*2026-04", class = "readimf_no_data")
})
