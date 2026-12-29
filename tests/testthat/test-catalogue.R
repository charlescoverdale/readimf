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
  weo <- strsplit(fixture("weo.csv"), "\n")[[1]]
  dated <- paste(paste0(weo, c(",PUBLICATION_DATE", rep(",2026-10-13T02:00:00Z", length(weo) - 1))), collapse = "\n")
  seen <- local_imf(list("data/" = dated, "structure/" = flows(c("WEO", "WEO_2026_APR_VINTAGE", "WEO_2025_OCT_VINTAGE"))))
  # One older than the newest past edition is refused before any figures are downloaded
  for (old in c("2020-04", "2026-01")) {
    expect_error(imf_weo(vintage = old), paste0(old, ".*2025-10.*2026-04.*latest"), class = "readimf_no_data")
  }
  expect_false(any(grepl("data/", seen$urls, fixed = TRUE)))
  # A newer one may be the present edition, and only the reply can tell
  expect_error(imf_weo("NGDP_RPCH", vintage = "2026-11"), "2025-10.*2026-04.*latest.*2026-10", class = "readimf_no_data")
  expect_true(any(grepl("data/", seen$urls, fixed = TRUE)))
  # The present edition by its date
  x <- imf_weo("NGDP_RPCH")
  expect_equal(attr(x, "imf_vintage"), "2026-10")
  expect_equal(attr(imf_weo("NGDP_RPCH", vintage = "2026-10"), "imf_vintage"), "2026-10")
  out <- cli::ansi_strip(cli::cli_fmt(utils::capture.output(print(x))))
  expect_match(paste(out, collapse = " "), "vintage 2026-10")
  # Without a date in the reply, "latest" is all there is to say
  local_imf(list("data/" = fixture("weo.csv"), "structure/" = flows(c("WEO", "WEO_2026_APR_VINTAGE"))))
  expect_equal(attr(imf_weo("NGDP_RPCH"), "imf_vintage"), "latest")
  expect_error(imf_weo("NGDP_RPCH", vintage = "2026-10"), "and \"2026-04\", and \"latest\"\\.", class = "readimf_no_data")
})
