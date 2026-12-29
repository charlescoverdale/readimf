# Checks on arguments. Each stops before anything is asked of the IMF.

IMF_ID <- "^[A-Za-z0-9_@$.*+-]+$"

# One id, such as "CPI" or "IMF.STA".
.imf_id <- function(x, arg, example) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || !grepl(IMF_ID, trimws(x))) {
    cli::cli_abort("{.arg {arg}} must be one id, such as {.val {example}}.", call = NULL)
  }
  trimws(x)
}

# Codes in upper case, once each. NULL means every value.
.imf_codes <- function(x, arg, example) {
  if (is.null(x)) return(NULL)
  if (!is.character(x) || length(x) == 0L || anyNA(x) || !all(grepl("^[A-Za-z0-9_]+$", trimws(x)))) {
    cli::cli_abort("{.arg {arg}} must be codes such as {.val {example}}, or NULL for all of them.",
                   call = NULL)
  }
  unique(toupper(trimws(x)))
}

.imf_countries <- function(x) {
  x <- .imf_codes(x, "country", "GBR")
  short <- x[nchar(x) == 2L]
  if (length(short) > 0L) {
    cli::cli_abort(c("{.arg country} takes codes of three letters, not {.val {short}}.",
                     i = "{.code imf_codelist(\"CL_COUNTRY\")} lists them."), call = NULL)
  }
  x
}

# One of a few words. An argument left alone is the whole set, and means the first.
.imf_choice <- function(x, arg, allowed) {
  if (identical(x, allowed)) return(allowed[1L])
  ok <- is.character(x) && length(x) == 1L && x %in% allowed
  if (!ok) cli::cli_abort("{.arg {arg}} must be one of {.val {allowed}}.", call = NULL)
  x
}

.imf_freq <- function(freq) {
  .imf_choice(if (is.character(freq)) toupper(freq) else freq, "freq", c("A", "Q", "M"))
}

.imf_check_years <- function(start, end) {
  one <- function(x, arg) {
    if (is.null(x)) return(NULL)
    y <- if (is.atomic(x)) suppressWarnings(as.numeric(x)) else NA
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

# Join the values of each dimension with "+" and the dimensions with ".".
.imf_key <- function(...) {
  paste(vapply(list(...), function(p) paste(p[nzchar(p)], collapse = "+"), ""), collapse = ".")
}
