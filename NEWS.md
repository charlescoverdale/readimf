# readimf (development version)

Every function and every IFS code was checked against the IMF's own files, and
the IFS codes against the last IFS release. Some results change.

## Wrong results, now fixed

* `imf_ifs("RAFA_USD")` returned reserves without gold. In IFS that code
  included gold, and now it does here: USD 254 billion for the United States in
  December 2025, not 243 billion. The old result is `imf_ifs("RAXG_USD")`, which
  is new.
* A request the IMF had no data for returned one row of missing values, as if it
  had worked. It is now an error that says what was asked for. If only some
  countries or indicators are missing, a warning names them.
* Columns of codes such as `T` were read as `TRUE`, and `001` as `1`. They stay as
  text.

## Things that never worked

* `imf_cofer()` with two or more currencies.
* `imf_data()` with no key, which should return every series.
* `imf_gfs(freq = "Q")`. The IMF keeps quarterly figures in another database, and
  the error now says how to get them.
* `imf_weo()` with an edition the IMF no longer serves gave an error about access
  rights. It now lists the editions there are.

## New

* A `reference_period` column gives the base of an index. It differs between
  countries, so levels cannot be compared without it.
* `country = NULL` works in `imf_cpi()`, `imf_gfs()` and `imf_ifs()`, and returns
  every country. The help said this needed an API key. It does not.
* `imf_ifs()` knows the real IFS code for inflation, `PCPI_PC_CP_A_PT`.
* `imf_ifs_map()` has a `notes` column, which says what changed.
* Codes can be in lower case, and a two-letter country code gets a helpful error.
  Years are checked before anything is downloaded.
* Errors have classes: `readimf_no_data`, `readimf_http_error` and
  `readimf_offline_error`.

## Other changes

* When the list of databases cannot be downloaded, the copy that comes with the
  package is used with a warning, and the next call tries again. Before, the old
  list stayed for the whole session without a word. The copy is up to date.
* A long wait asked for by the server is reported, not slept through.
* The help is corrected: values are in single units, not in the scale the IMF
  displays; the IMF's UK inflation is CPIH; the reserve currency shares are of all
  reserves since the IMF's December 2025 revision; and government finance follows
  the IMF's own accounting.
* The README and the guide are built by running their code.
* Needs httr2 1.2.2 or later.

# readimf 0.1.1

## Leaving a dimension out now returns every value, as documented

`imf_weo()` documents `country = NULL` and `indicator = NULL` as "every
economy" and "every indicator", and `imf_data()` documents an empty key
element as a wildcard. All of them returned a single blank row instead:
the IMF's SDMX 3.0 API reads an empty key position as "no value", not
"any value". For example `imf_weo(indicator = "NGDP_RPCH")` returned one
empty row; it now returns all 208 economies. Empty key positions are now
sent as the SDMX 3.0 wildcard `*`.

## Examples

Network examples are wrapped in `try()`, so an unreachable IMF API prints
a message instead of failing `R CMD check --run-donttest`.

# readimf 0.1.0

* Initial CRAN release.
* Access International Monetary Fund data through the new IMF 'SDMX' 3.0 API
  at <https://data.imf.org>, returned as a tidy `imf_tbl` with provenance.
* `imf_weo()` downloads World Economic Outlook series, including historical
  forecast vintages.
* `imf_data()` fetches any data flow by key. `imf_dataflows()`, `imf_search()`,
  `imf_codelist()`, `imf_countries()` and `imf_dimensions()` browse the
  catalogue and metadata.
* `imf_ifs()` routes retired International Financial Statistics codes to their
  new thematic data flows, and `imf_ifs_map()` shows the crosswalk.
* Named database wrappers with sensible defaults: `imf_cpi()`, `imf_dots()`
  (bilateral goods trade), `imf_cofer()` (reserve currency composition),
  `imf_commodity()` (primary commodity prices) and `imf_gfs()` (government
  finance). Balance of payments and financial soundness indicators are defined
  in the API but not yet populated, and will follow.
