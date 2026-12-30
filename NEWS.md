# readimf (development version)

## The policy rate is not always for the end of the month

The help of `imf_ifs()` called `FPOLM_PA` the central bank policy rate at the end of the
period. The IMF does not say so, and for Israel and the United States in 2001 it is an
average over the month. The help now says what was found.

## Which edition, and which unit

* `imf_weo()` says which edition of the World Economic Outlook you have, such as 2026-10,
  from the date in the IMF's reply. It used to say only `"latest"`, which means something
  else every April and October. `vintage = "2026-10"` also works for the present edition.
* `imf_data()` keeps the IMF's unit, in the column `unit`, and says when figures are in
  millions, in the column `unit_mult`. The help said that values are always in single
  units. That is so in the main databases, but `ICSD`, `ESG_FINANCE` and
  `AI_HUB_AI_INVESTMENT` are in billions or millions.
* The central bank policy rate in `imf_ifs()` is labelled as the rate at the end of the
  period. A figure for a year is the one for December, not an average.

## Cut to eight functions

The package had 14 functions. Five of them did what one line of `imf_data()` or
`imf_codelist()` does, and one was a table that is now on a help page. Fewer functions
are quicker to repair when the IMF changes something. All the data are still there.

| Removed | Use instead |
|---|---|
| `imf_dots("USA", "GBR")` | `imf_data("IMTS", list("USA", "XG_FOB_USD", "GBR", "M"))`. For imports, `"MG_CIF_USD"` |
| `imf_cofer("USD")` | `imf_data("COFER", list("G001", "AFXRA", "CI_USD", "SHRO_PT", "Q"))`. For dollars in place of shares, `"NV_USD"` |
| `imf_commodity("POILWTI", "usd")` | `imf_data("PCPS", list("G001", "POILWTI", "USD", "M"))`. For the index, `"INDEX"`; its change on a year, `"INDEX_PCHY"`; its change on the last period, `"INDEX_PCH"` |
| `imf_gfs("GBR")` | `imf_data("GFS_SOO", list("GBR", "S13", "G1", "G1_T", "XDC", "A"))`. For spending, `"G2M", "G2M_T"`; for per cent of GDP, `"POGDP_PT"` |
| `imf_countries()` | `imf_codelist("CL_COUNTRY")` |
| `imf_ifs_map()` | The table in `?imf_ifs` |

Each was run against the function it replaces on 28 December 2026 and gave the same
data. Add `start` and `end` for the years, as before.

The guide has gone too. The README has new examples.

## Corrections: results change

Results from version 0.1.1 that use any of these should be run again.

* **`imf_ifs("RAFA_USD")` left out gold.** In International Financial Statistics (IFS)
  that code included it, and now it does here: USD 254 billion for the United States in
  December 2025, not 243 billion. The old result is `imf_ifs("RAXG_USD")`, which is new.
* A request the IMF had no data for returned a row or more of missing values, as if it
  had worked. It is now an error that says what was asked for. If only some countries or
  indicators are missing, a warning names them.
* Columns of codes such as `T` were read as `TRUE`, and `001` as `1`. They stay as text.
* The names in `imf_data(key = list(FREQUENCY = "A", COUNTRY = "GBR"))` were ignored, and
  the order decided. They are now matched to the dimensions of the database, and you can
  leave some out.

## New features

* `imf_weo()` has a column `forecast`: `TRUE` for the years after the last one with
  official statistics, which the IMF gives for each country and indicator. The help
  explains where it is `NA`.
* `imf_cpi()` and `imf_ifs()` have a column `reference_period` for an index: the period
  in which it is 100. It differs between countries, so levels cannot be compared.
* `country = NULL` returns every country in `imf_cpi()` and `imf_ifs()`. The help said
  that this needed a key from the IMF. It does not.
* `imf_ifs()` knows the real IFS code for inflation, `PCPI_PC_CP_A_PT`.

## Fixes

* `imf_data()` with no key failed. It returns the whole database.
* `imf_weo()` with an edition the IMF does not serve gave an error about access rights.
  It now lists the editions there are, and for an old one it does so before it downloads
  any figures.
* When the IMF could not be reached, `imf_dataflows()` returned an old list that came
  with the package, and kept it for the session. It is now an error. The list has gone.
* Every argument is checked before anything is sent, and the message names the argument.
  Codes can be in lower case, except in a key for `imf_data()`.
* Errors have classes: `readimf_no_data`, `readimf_http_error` and
  `readimf_offline_error`. A web page or an empty file in place of data is an error.
* A long wait asked for by the IMF is reported, not slept through. Requests are spaced
  out to about one a second.
* The help says what it left out: that the IMF's UK inflation is CPIH, and that some old
  series are out of date.
* Needs httr2 1.2.2 or later.

## If you used a removed function

These faults are in version 0.1.1:

* `imf_cofer()` failed with two or more currencies. Its help said that shares are of
  allocated reserves, those whose currency is reported. From 2000 they are of all
  foreign exchange reserves, because since December 2025 the IMF estimates the rest.
* `imf_gfs(freq = "Q")` never worked. Quarterly figures are in another database:
  `imf_data("QGFS", list("GBR", "SOO", "S13", "G1_T_XDC", "Q"))`.
* `imf_dots()` said that the United Kingdom does not report its trade. It does.

# readimf 0.1.1

## Leaving a dimension out now returns every value, as documented

`imf_weo()` documents `country = NULL` and `indicator = NULL` as "every
economy" and "every indicator", and `imf_data()` documents an empty key
element as a wildcard. All of them returned a single blank row instead:
the IMF's SDMX 3.0 API reads an empty key position as "no value", not
"any value". For example `imf_weo(indicator = "NGDP_RPCH")` returned one
empty row; it now returns every economy and country group. Empty key positions are now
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
