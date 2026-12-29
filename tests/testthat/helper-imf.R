# A stand-in for the IMF's service. No test but test-live.R uses the internet.
#
# The files in the fixtures folder have the layout of the IMF's replies of December
# 2026, but the figures in them are made up: none is an IMF statistic. nothing.csv
# has no figures. It is the reply to a request for a country that does not exist.
fixture <- function(name) paste(readLines(test_path("fixtures", name)), collapse = "\n")

# `reply` is the text of the reply, or several, by a piece of the address.
local_imf <- function(reply, status = 200L, headers = list(), env = parent.frame()) {
  seen <- new.env()
  seen$urls <- character()
  httr2::local_mocked_responses(function(req) {
    seen$urls <- c(seen$urls, utils::URLdecode(req$url))
    hit <- if (is.null(names(reply))) 1L else which(vapply(names(reply), grepl, NA, x = req$url, fixed = TRUE))[1L]
    body <- reply[[hit]]
    httr2::response(status, url = req$url, headers = headers,
                    body = if (nzchar(body)) charToRaw(enc2utf8(body)) else raw())
  }, env = env)
  seen
}

local_imf_down <- function(env = parent.frame()) {
  httr2::local_mocked_responses(function(req) stop("Could not resolve host {x}"), env = env)
}

# A new R session: no list of data flows yet.
local_session <- function(env = parent.frame()) {
  old <- .imf_env$dataflows
  .imf_env$dataflows <- NULL
  withr::defer(.imf_env$dataflows <- old, envir = env)
}

flows <- function(ids, names = ids) {
  item <- sprintf('{"id":"%s","name":"%s","agencyID":"IMF.STA","version":"1.0.0"}', ids, names)
  sprintf('{"data":{"dataflows":[%s]}}', paste(item, collapse = ","))
}
dimensions <- function(ids) {
  sprintf('{"data":{"dataStructures":[{"dataStructureComponents":{"dimensionList":{"dimensions":[%s]}}}]}}',
          paste(sprintf('{"id":"%s"}', ids), collapse = ","))
}
