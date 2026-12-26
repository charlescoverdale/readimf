# How the package talks to the IMF's SDMX 3.0 service.
#
# The service answers in ways that hide what went wrong:
# - no data for a valid request: HTTP 200 and one row with every cell empty;
# - an unknown data flow, or too many dimensions in the key: HTTP 403 with an
#   empty body, as if the user lacked permission;
# - an unknown codelist: HTTP 204 with an empty body.
# Each becomes its own error class here, so that callers can tell them apart:
# readimf_no_data, readimf_http_error, readimf_offline_error.

.imf_base_url <- function() {
  getOption("readimf.base_url", "https://api.imf.org/external/sdmx/3.0/")
}

.imf_user_agent <- function() {
  "readimf R package (https://github.com/charlescoverdale/readimf)"
}

.imf_api_key <- function() {
  key <- Sys.getenv("IMF_API_KEY", unset = "")
  if (nzchar(key)) key else NULL
}

# Send one request and return the body as text, or NULL if there is none.
# `what` names the thing asked for, in error messages.
.imf_get <- function(path, accept, what) {
  req <- httr2::request(paste0(.imf_base_url(), path))
  req <- httr2::req_headers(req, Accept = accept)
  req <- httr2::req_user_agent(req, .imf_user_agent())
  key <- .imf_api_key()
  if (!is.null(key)) {
    req <- httr2::req_headers_redacted(req, `Ocp-Apim-Subscription-Key` = key)
  }
  req <- httr2::req_timeout(req, getOption("readimf.timeout", 120))
  req <- httr2::req_throttle(req, capacity = 60, fill_time_s = 60, realm = "readimf")
  req <- httr2::req_retry(
    req, max_tries = 3L, max_seconds = 60,
    # httr2 sleeps for as long as the server asks, whatever `max_seconds` says.
    # Report a long wait and let the user choose.
    is_transient = function(resp) {
      wait <- httr2::resp_retry_after(resp)
      httr2::resp_status(resp) %in% c(429L, 500L, 502L, 503L, 504L) &&
        (is.na(wait) || wait <= 20)
    }
  )
  req <- httr2::req_error(req, is_error = function(resp) FALSE)

  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    reason <- conditionMessage(if (is.null(e$parent)) e else e$parent)
    cli::cli_abort(c(
      "Could not reach the IMF's data service.",
      i = "It may be busy, or your connection may be down.",
      x = "{reason}"
    ), class = "readimf_offline_error", call = NULL)
  })

  status <- httr2::resp_status(resp)
  if (status >= 400L) .imf_refused(status, what)
  if (!httr2::resp_has_body(resp)) return(NULL)
  httr2::resp_body_string(resp, encoding = "UTF-8")
}

.imf_refused <- function(status, what) {
  why <- if (status == 429L) {
    "The IMF has had too many requests from you. Wait a few minutes and try again."
  } else if (status >= 500L) {
    "The service is temporarily unavailable. Try again later."
  } else {
    c("The IMF gives this reply when a data flow does not exist, or a key has more dimensions than the data flow.",
      i = "{.fn imf_search} finds data flows and {.fn imf_dimensions} shows what goes in a key.")
  }
  names(why)[1L] <- "i"
  cli::cli_abort(c("The IMF refused the request for {what} (HTTP {status}).", why),
                 class = "readimf_http_error", call = NULL)
}

.imf_no_data <- function(what, hint = NULL) {
  cli::cli_abort(c("The IMF has no data for {what}.", i = hint),
                 class = "readimf_no_data", call = NULL)
}

# One data query, as a data frame of text with empty cells as NA.
.imf_fetch <- function(agency, flow, key = "", version = "+", what = flow, hint = NULL) {
  path <- paste0("data/dataflow/", agency, "/", flow, "/", version, "/", .imf_wildcard(key))
  txt <- .imf_get(path, "application/vnd.sdmx.data+csv;version=2.0.0", what)
  if (is.null(txt)) .imf_no_data(what, hint)
  df <- .imf_parse_csv(txt)
  if (is.null(df)) {
    cli::cli_abort(c(
      "The IMF's reply to the request for {what} was not a data file.",
      i = "The service may be under maintenance. Try again later."
    ), class = "readimf_http_error", call = NULL)
  }
  if (nrow(df) == 0L) .imf_no_data(what, hint)
  attr(df, "imf_url") <- paste0(.imf_base_url(), path)
  df
}

# Everything is read as text. Guessing turns the code "T" into TRUE and "001"
# into 1. The row of empty cells the IMF sends for "no data" is dropped; it also
# turns up at the end of some full replies. NULL if this is not a data file.
.imf_parse_csv <- function(txt) {
  if (!startsWith(txt, "STRUCTURE")) return(NULL)
  df <- utils::read.csv(text = txt, colClasses = "character", check.names = FALSE,
                        na.strings = "", encoding = "UTF-8")
  own <- !grepl("^(STRUCTURE|ACTION)", names(df))
  filled <- rowSums(!is.na(df[own])) > 0
  if ("TIME_PERIOD" %in% names(df)) filled <- filled & !is.na(df$TIME_PERIOD)
  df[filled, , drop = FALSE]
}

# Reduce the IMF's columns to the dimensions, period and value. An index also
# keeps its reference period, without which the level means nothing.
.imf_tidy <- function(df) {
  source <- attr(df, "imf_url")
  nms <- names(df)
  tp <- match("TIME_PERIOD", nms)
  if (is.na(tp) || !"OBS_VALUE" %in% nms) {
    names(df) <- tolower(nms)
    return(df)
  }
  dims <- nms[seq_len(tp - 1L)]
  dims <- dims[!grepl("^(STRUCTURE|ACTION)", dims)]
  out <- df[c(dims, "TIME_PERIOD", "OBS_VALUE")]
  names(out) <- tolower(names(out))
  names(out)[match(c("time_period", "obs_value"), names(out))] <- c("period", "value")
  names(out)[names(out) == "frequency"] <- "freq"

  # A few data flows hold text, not numbers. Leave those as they are.
  number <- suppressWarnings(as.numeric(out$value))
  if (!any(is.na(number) & !is.na(out$value))) out$value <- number
  if (all(grepl("^[0-9]{4}$", out$period))) out$period <- as.integer(out$period)

  base <- df[["REFERENCE_PERIOD"]]
  if (!is.null(base) && !all(is.na(base))) out$reference_period <- base

  sort_by <- out[setdiff(names(out), c("value", "reference_period"))]
  out <- out[do.call(order, c(unname(as.list(sort_by)), method = "radix")), , drop = FALSE]
  rownames(out) <- NULL
  attr(out, "imf_url") <- source
  out
}

# Join the values of each dimension with "+" and the dimensions with ".".
.imf_key <- function(...) {
  parts <- vapply(list(...), function(p) {
    paste(as.character(p[!is.na(p) & nzchar(p)]), collapse = "+")
  }, character(1))
  paste(parts, collapse = ".")
}

# The IMF reads an empty position in a key as "no value", not "any value", so
# "..A" returns nothing. "*" means any value, for one dimension or for all.
.imf_wildcard <- function(key) {
  if (!nzchar(key)) return("*")
  parts <- strsplit(paste0(key, "."), ".", fixed = TRUE)[[1L]]
  parts[!nzchar(parts)] <- "*"
  paste(parts, collapse = ".")
}

# --- Arguments ---------------------------------------------------------------

# Codes in upper case, once each. NULL means every value.
.imf_codes <- function(x, arg, countries = FALSE) {
  if (is.null(x)) return(NULL)
  if (!is.character(x) || length(x) == 0L || anyNA(x) || !all(grepl("^[A-Za-z0-9_]+$", trimws(x)))) {
    cli::cli_abort("{.arg {arg}} must be codes such as {.val {if (countries) 'GBR' else 'NGDP_RPCH'}}, or NULL for all of them.",
                   call = NULL)
  }
  x <- unique(toupper(trimws(x)))
  short <- x[nchar(x) == 2L]
  if (countries && length(short) > 0L) {
    cli::cli_abort(c("{.arg {arg}} takes codes of three letters, not {.val {short}}.",
                     i = "{.fn imf_countries} lists them."), call = NULL)
  }
  x
}

.imf_freq <- function(freq, allowed = c("A", "Q", "M")) {
  ok <- is.character(freq) && length(freq) == 1L && toupper(freq) %in% allowed
  if (!ok) cli::cli_abort("{.arg freq} must be one of {.val {allowed}}.", call = NULL)
  toupper(freq)
}

.imf_check_years <- function(start, end) {
  one <- function(x, arg) {
    if (is.null(x)) return(NULL)
    y <- suppressWarnings(as.numeric(x))
    if (length(y) != 1L || is.na(y) || y != round(y) || y < 1000 || y > 9999) {
      cli::cli_abort("{.arg {arg}} must be a year, such as {.val {2020}}.", call = NULL)
    }
    as.integer(y)
  }
  start <- one(start, "start")
  end <- one(end, "end")
  if (!is.null(start) && !is.null(end) && start > end) {
    cli::cli_abort("{.arg start} ({start}) is after {.arg end} ({end}).", call = NULL)
  }
  list(start = start, end = end)
}

# Name what was asked for and not returned.
.imf_warn_missing <- function(asked, got, arg) {
  gone <- setdiff(asked, got)
  if (length(gone) > 0L) {
    cli::cli_warn("The IMF has no data here for {.arg {arg}} {.val {gone}}.", call = NULL)
  }
}
