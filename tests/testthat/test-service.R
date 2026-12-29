# What happens when the IMF's service is down, has changed or has nothing to send

calls <- list(
  function() imf_data("X", "a", agency = "IMF"), imf_weo, imf_cpi, function() imf_ifs("FPOLM_PA", "GBR"),
  imf_dataflows, function() imf_search("x"), function() imf_dimensions("X", "IMF"), function() imf_codelist("CL_X")
)

test_that("every function stops with a plain message if the service is down or has changed", {
  local_session()
  for (f in calls) {
    local_imf_down()
    expect_error(f(), "Could not get .* from the IMF.*Could not resolve host \\{x\\}.*internet connection",
                 class = "readimf_offline_error")
    for (body in c("<!DOCTYPE html><html><body>We have moved</body></html>", "{}", "STRUCTURE")) {
      local_imf(body)
      expect_error(f(), "not in the expected form.*readimf/issues", class = "readimf_http_error")
    }
    local_imf("", status = 503L)
    expect_error(f(), "HTTP 503.*Try again later", class = "readimf_http_error")
  }
})

test_that("a reply with nothing in it is an error, not a blank row", {
  local_session()
  for (f in calls[1:4]) for (body in c(fixture("nothing.csv"), "")) {
    local_imf(body)
    expect_error(f(), "The IMF has no data for", class = "readimf_no_data")
  }
  expect_error(imf_ifs("FPOLM_PA", "GBR"), "IFS series FPOLM_PA for GBR.*data flow MFS_IR")
  local_imf("", status = 204L)
  expect_error(imf_codelist("CL_NOPE"), "no list of codes CL_NOPE from IMF.*IMF.STA", class = "readimf_no_data")
  # The blank row also turns up at the end of a full reply.
  local_imf(paste0(fixture("cpi.csv"), "\n", sub("^[^\n]*\n", "", fixture("nothing.csv"))))
  expect_equal(nrow(imf_cpi(freq = "A")), 4L)
})

test_that("a refusal says what it is likely to mean", {
  # The IMF answers 403 with no text for a data flow it does not have.
  local_imf("", status = 403L)
  expect_error(imf_data("X", "a.b", agency = "IMF"), "HTTP 403.*does not exist", class = "readimf_http_error")
  local_imf("", status = 429L)
  expect_error(imf_cpi("GBR"), "too many requests", class = "readimf_http_error")
})

test_that("a server that asks for an hour's wait is not waited for", {
  busy <- function(...) httr2::response(503L, headers = list(...))
  expect_true(.imf_worth_a_wait(busy()))
  expect_true(.imf_worth_a_wait(busy(`Retry-After` = "5")))
  expect_false(.imf_worth_a_wait(busy(`Retry-After` = "3600")))
})

test_that("a key is sent if there is one, and never shown", {
  withr::local_envvar(IMF_API_KEY = "not-a-real-key")
  sent <- NULL
  httr2::local_mocked_responses(function(req) {
    sent <<- req
    httr2::response(body = charToRaw(fixture("cpi.csv")))
  })
  imf_cpi()
  expect_equal(httr2::req_get_headers(sent, "reveal")$`Ocp-Apim-Subscription-Key`, "not-a-real-key")
  expect_false(any(grepl("not-a-real-key", utils::capture.output(print(sent), type = "output"))))
})
