flows <- function(ids, names = ids) {
  item <- sprintf('{"id":"%s","name":"%s","agencyID":"IMF.STA","version":"1.0.0"}', ids, names)
  sprintf('{"data":{"dataflows":[%s]}}', paste(item, collapse = ","))
}
reply <- function(body) httr2::response(body = charToRaw(body))
forget <- function(env = parent.frame()) {
  old <- .imf_env$dataflows
  .imf_env$dataflows <- NULL
  do.call(on.exit, list(bquote(.imf_env$dataflows <- .(old)), add = TRUE), envir = env)
}

test_that("the catalogue is downloaded once, and again on request", {
  forget()
  n <- 0L
  httr2::local_mocked_responses(function(req) {
    n <<- n + 1L
    reply(flows(c("WEO", "CPI"), c("World Economic Outlook", "Consumer Price Index")))
  })
  x <- imf_dataflows()
  expect_named(x, c("id", "name", "agency", "version"))
  expect_equal(x$id, c("WEO", "CPI"))
  imf_dataflows()
  expect_equal(imf_search("PRICE")$id, "CPI")
  expect_equal(n, 1L)
  imf_dataflows(refresh = TRUE)
  expect_equal(n, 2L)
  expect_error(imf_search(c("a", "b")), "one string")
})

test_that("a failure gives the bundled copy once, and is not remembered", {
  # Until 0.1.1 one failed call left the old list in place for the session.
  forget()
  httr2::local_mocked_responses(function(req) stop("no connection"))
  expect_warning(old <- imf_dataflows(), "may be out of date")
  expect_gt(nrow(old), 200L)
  expect_true("WEO" %in% old$id)
  httr2::local_mocked_responses(function(req) reply(flows("NEW")))
  expect_no_warning(new <- imf_dataflows())
  expect_equal(new$id, "NEW")
})

test_that("codelists and dimensions are read", {
  httr2::local_mocked_responses(function(req) {
    reply('{"data":{"codelists":[{"codes":[{"id":"GBR","name":"United Kingdom"},{"id":"X"}]}]}}')
  })
  x <- imf_codelist("CL_COUNTRY")
  expect_equal(x$code, c("GBR", "X"))
  expect_equal(x$label, c("United Kingdom", NA))
  httr2::local_mocked_responses(function(req) {
    reply('{"data":{"dataStructures":[{"dataStructureComponents":{"dimensionList":{"dimensions":[{"id":"COUNTRY"},{"id":"FREQUENCY"}]}}}]}}')
  })
  x <- imf_dimensions("WEO", agency = "IMF.RES")
  expect_equal(x$position, 0:1)
  expect_equal(x$dimension, c("COUNTRY", "FREQUENCY"))
})

test_that("an unknown data flow is reported before it is asked for", {
  forget()
  httr2::local_mocked_responses(function(req) reply(flows("WEO")))
  expect_error(imf_data("NOPE", "a"), "Unknown data flow")
})

test_that("an edition of the WEO is checked against the catalogue", {
  forget()
  httr2::local_mocked_responses(function(req) {
    reply(flows(c("WEO", "WEO_2026_APR_VINTAGE", "WEO_2025_OCT_VINTAGE", "CPI_2026_MAY_VINTAGE")))
  })
  expect_equal(.imf_weo_flow("latest"), "WEO")
  expect_equal(.imf_weo_flow(NULL), "WEO")
  expect_equal(.imf_weo_flow("2025-10"), "WEO_2025_OCT_VINTAGE")
  expect_error(.imf_weo_flow("2020-04"), "2025-10.*2026-04", class = "readimf_no_data")
})

test_that("the IFS map covers each code once and says what changed", {
  m <- imf_ifs_map()
  expect_named(m, c("ifs_code", "description", "agency", "dataflow", "key_template", "default_freq", "notes"))
  expect_false(anyDuplicated(m$ifs_code) > 0)
  expect_true(all(grepl("^\\{country\\}\\..*\\.\\{freq\\}$", m$key_template)))
  # Gold is in RAFA_USD and not in RAXG_USD. They were the wrong way round.
  expect_match(imf_ifs_map("RAFA_USD")$key_template, "TRGNV_REVS")
  expect_match(imf_ifs_map("raxg_usd")$key_template, "RXF11_REVS")
  expect_match(imf_ifs_map("RAFA_USD")$notes, "millions")
  expect_error(imf_ifs_map("NOPE"), "No IFS mapping")
})

test_that("a table prints its source, also after subsetting", {
  x <- .new_imf_tbl(data.frame(country = c("GBR", "USA"), period = 2020:2021, value = 1:2), "WEO", "IMF.RES", vintage = "2025-10")
  out <- paste(cli::ansi_strip(cli::cli_fmt(utils::capture.output(print(x)))), collapse = " ")
  expect_match(out, "IMF.RES/WEO.*vintage 2025-10")
  expect_match(out, "2 rows, 2 countries or groups, 2020 to 2021")
  attributes(x)[c("imf_agency", "imf_dataflow", "imf_vintage")] <- NULL
  expect_no_error(cli::cli_fmt(utils::capture.output(print(x[0, ]))))
})
