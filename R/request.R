# How the package talks to the IMF's data service.
#
# The service answers in ways that hide what went wrong:
# - no data for a valid request: HTTP 200 and one row with every cell empty;
# - an unknown data flow, or too many dimensions in the key: HTTP 403 with an
#   empty body, as if the user lacked permission;
# - an unknown codelist: HTTP 204 with an empty body.
# Each becomes its own error class here, so that a script can tell them apart:
# readimf_no_data, readimf_http_error, readimf_offline_error.

IMF_SERVICE <- "https://api.imf.org/external/sdmx/3.0/"
IMF_ISSUES  <- "https://github.com/charlescoverdale/readimf/issues"

# Send one request and return the body as text, or NULL if there is none.
# `what` names the thing asked for, in error messages.
.imf_get <- function(path, accept, what) {
  req <- httr2::request(paste0(IMF_SERVICE, path)) |>
    httr2::req_headers(Accept = accept) |>
    httr2::req_user_agent("readimf R package (https://github.com/charlescoverdale/readimf)") |>
    httr2::req_timeout(120) |>
    httr2::req_throttle(capacity = 5, fill_time_s = 5) |>
    httr2::req_retry(max_tries = 3, retry_on_failure = TRUE, backoff = function(i) 1,
                     is_transient = .imf_worth_a_wait) |>
    httr2::req_error(is_error = function(resp) FALSE)
  key <- Sys.getenv("IMF_API_KEY")
  if (nzchar(key)) req <- httr2::req_headers_redacted(req, `Ocp-Apim-Subscription-Key` = key)

  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    reason <- conditionMessage(if (is.null(e$parent)) e else e$parent)
    cli::cli_abort(c(
      "Could not get {what} from the IMF: {.url {IMF_SERVICE}} did not answer.",
      x = "{reason}",
      i = "Check your internet connection, or try again later."
    ), class = "readimf_offline_error", call = NULL)
  })

  status <- httr2::resp_status(resp)
  if (status >= 400L) .imf_refused(status, what)
  if (!httr2::resp_has_body(resp)) return(NULL)
  httr2::resp_body_string(resp, encoding = "UTF-8")
}

# httr2 sleeps for as long as the server asks, which can be an hour. Report a
# long wait and let the user choose.
.imf_worth_a_wait <- function(resp) {
  wait <- httr2::resp_retry_after(resp)
  httr2::resp_status(resp) %in% c(429L, 500L, 502L, 503L, 504L) && (is.na(wait) || wait <= 20)
}

.imf_refused <- function(status, what) {
  why <- if (status == 429L) {
    c(i = "The IMF has had too many requests from you. Wait a few minutes and try again.")
  } else if (status >= 500L) {
    c(i = "The service is temporarily unavailable. Try again later.")
  } else {
    c(i = "The IMF gives this reply when a data flow does not exist, or a key has more dimensions than the data flow.",
      i = "{.fn imf_search} finds data flows and {.fn imf_dimensions} shows what goes in a key.")
  }
  cli::cli_abort(c("The IMF refused the request for {what} (HTTP {status}).", why),
                 class = "readimf_http_error", call = NULL)
}

.imf_no_data <- function(what, hint = NULL) {
  cli::cli_abort(c("The IMF has no data for {what}.", i = hint),
                 class = "readimf_no_data", call = NULL)
}

# A reply that is not what it should be, such as a web page.
.imf_unreadable <- function(what) {
  cli::cli_abort(c(
    "The IMF's reply to the request for {what} was not in the expected form.",
    i = "The service may be under maintenance. Try again later.",
    i = "If it goes on, please report it at {.url {IMF_ISSUES}}."
  ), class = "readimf_http_error", call = NULL)
}

# One part of a description of the IMF's data, as a list.
.imf_get_json <- function(path, part, what, hint = NULL) {
  txt <- .imf_get(paste0("structure/", path), "application/json", what)
  if (is.null(txt)) {
    cli::cli_abort(c("The IMF has no {what}.", i = hint), class = "readimf_no_data", call = NULL)
  }
  out <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE)$data[[part]], error = function(e) NULL)
  if (length(out) == 0L) .imf_unreadable(what)
  out
}

# One text field of every item in a list. NA where an item does not have it.
.imf_field <- function(items, name) {
  vapply(items, function(x) if (is.null(x[[name]])) NA_character_ else as.character(x[[name]])[[1L]], "")
}

# The IMF's reply to one data query, as a data frame of text with empty cells as
# NA. Guessing the types turns the code "T" into TRUE and "001" into 1. The row
# of empty cells the IMF sends for "no data" is dropped; it also turns up at the
# end of some full replies.
.imf_fetch <- function(agency, flow, key, version, query, what, hint) {
  path <- paste0("data/dataflow/", agency, "/", flow, "/", version, "/", .imf_wildcard(key), query)
  txt <- .imf_get(path, "application/vnd.sdmx.data+csv;version=2.0.0", what)
  if (is.null(txt)) .imf_no_data(what, hint)
  if (!startsWith(txt, "STRUCTURE")) .imf_unreadable(what)
  df <- utils::read.csv(text = txt, colClasses = "character", check.names = FALSE,
                        na.strings = "", encoding = "UTF-8")
  if (!all(c("TIME_PERIOD", "OBS_VALUE") %in% names(df))) .imf_unreadable(what)
  df <- df[!is.na(df$TIME_PERIOD), , drop = FALSE]
  if (nrow(df) == 0L) .imf_no_data(what, hint)
  attr(df, "imf_url") <- paste0(IMF_SERVICE, path)
  df
}

# The IMF reads an empty position in a key as "no value", not "any value", so
# "..A" returns nothing. "*" means any value, for one dimension or for all.
.imf_wildcard <- function(key) {
  if (!nzchar(key)) return("*")
  parts <- strsplit(paste0(key, "."), ".", fixed = TRUE)[[1L]]
  parts[!nzchar(parts)] <- "*"
  paste(parts, collapse = ".")
}

# Reduce the IMF's columns to the dimensions, period and value. An index also
# keeps its reference period, without which the level means nothing. `base` says
# whether this is an index: TRUE, FALSE, or NULL to go by the reply.
.imf_tidy <- function(df, base = NULL) {
  nms  <- names(df)
  dims <- nms[seq_len(match("TIME_PERIOD", nms) - 1L)]
  dims <- dims[!grepl("^(STRUCTURE|ACTION)", dims)]
  out  <- df[c(dims, "TIME_PERIOD", "OBS_VALUE")]
  names(out) <- c(tolower(dims), "period", "value")
  names(out)[names(out) == "frequency"] <- "freq"

  # A few data flows hold text, not numbers. Leave those as they are.
  number <- suppressWarnings(as.numeric(out$value))
  if (!any(is.na(number) & !is.na(out$value))) out$value <- number
  if (all(grepl("^[0-9]{4}$", out$period))) out$period <- as.integer(out$period)

  reference <- df[["REFERENCE_PERIOD"]]
  if (is.null(reference)) reference <- rep(NA_character_, nrow(df))
  if (if (is.null(base)) !all(is.na(reference)) else base) out$reference_period <- reference
  # Only imf_data() leaves `base` open. The other functions have known units. SCALE is
  # left out: it is how the IMF displays a figure, not what the figure is in.
  if (is.null(base)) {
    unit <- setdiff(c("UNIT", "UNIT_MEASURE"), dims)
    unit <- Find(function(u) !all(is.na(df[[u]])), intersect(unit, nms))
    if (length(unit) && !"unit" %in% names(out)) out$unit <- df[[unit]]
    power <- suppressWarnings(as.numeric(df[["UNIT_MULT"]]))
    if (!"UNIT_MULT" %in% dims && any(power %in% setdiff(power, c(0, NA)))) out$unit_mult <- power
  }
  if ("LATEST_ACTUAL_ANNUAL_DATA" %in% nms) out$latest_actual <- df$LATEST_ACTUAL_ANNUAL_DATA

  sort_by <- unname(as.list(out[c(tolower(sub("^FREQUENCY$", "FREQ", dims)), "period")]))
  out <- out[do.call(order, c(sort_by, method = "radix")), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Fetch, tidy, keep the years asked for and label the result.
.imf_series <- function(agency, flow, key, years, what, hint = NULL, version = "+",
                        query = "", base = NULL, vintage = NULL) {
  raw <- .imf_fetch(agency, flow, key, version, query, what, hint)
  out <- .imf_tidy(raw, base)
  year <- as.integer(substr(out$period, 1L, 4L))
  keep <- year >= max(years$start, -Inf) & year <= min(years$end, Inf)
  if (!any(keep)) {
    .imf_no_data(paste0(what, " in the years you asked for"),
                 paste0("It has data from ", min(year), " to ", max(year), "."))
  }
  out <- out[keep, , drop = FALSE]
  rownames(out) <- NULL
  # The edition of the World Economic Outlook, from its date of publication
  edition <- grep("^[0-9]{4}-[0-9]{2}-", raw[["PUBLICATION_DATE"]], value = TRUE)
  if (identical(vintage, "latest") && length(edition) > 0L) vintage <- substr(max(edition), 1L, 7L)
  .new_imf_tbl(out, dataflow = flow, agency = agency, source = attr(raw, "imf_url"), vintage = vintage)
}

# "consumer prices for GBR, USA (monthly)"
.imf_what <- function(name, codes, freq) {
  paste0(name, if (!is.null(codes)) paste(" for", paste(codes, collapse = ", ")),
         " (", switch(freq, A = "annual", Q = "quarterly", M = "monthly"), ")")
}
