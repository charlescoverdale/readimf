
<!-- README.md is made from README.Rmd: install the package, then run rmarkdown::render("README.Rmd"). -->

# readimf

<!-- badges: start -->

[![CRAN
status](https://www.r-pkg.org/badges/version/readimf)](https://CRAN.R-project.org/package=readimf)
[![CRAN
downloads](https://cranlogs.r-pkg.org/badges/readimf)](https://CRAN.R-project.org/package=readimf)
[![Total
Downloads](https://cranlogs.r-pkg.org/badges/grand-total/readimf)](https://CRAN.R-project.org/package=readimf)
[![Lifecycle:
stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable)
[![License:
MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
<!-- badges: end -->

Download the International Monetary Fund’s forecasts and statistics into
R.

## The IMF has a number for almost every economy. Some of them have not happened yet.

Twice a year the International Monetary Fund (IMF) publishes the World
Economic Outlook: growth, inflation, debt and more for about 200
economies, from 1980 to five years ahead. It also collects what
countries report about their prices, trade, reserves and interest rates.
If you want to compare Britain with Brazil, this is a good place to
start.

The data are free and need no account. They are not simple to use:

- **There are 110 databases,** not counting past editions, and each has
  its own way of asking. UK growth is `GBR.NGDP_RPCH.A` in one, and the
  UK price index is `GBR.CPI._T.IX.M` in another
- **The past and the future look the same.** Growth comes as one column
  of numbers up to 2031. The IMF knows the last year with official
  figures for each country, but its reply does not include it unless you
  ask
- **The old codes are gone.** Many scripts asked for series from
  International Financial Statistics, such as `PCPI_IX`. In March 2025
  the IMF
  [announced](https://data.imf.org/en/news/accessing%20international%20financial%20statistics)
  the end of this as a single dataset. The series are now spread over
  other databases, under new codes
- **“No data” looks like data.** Ask for a country that has none, and
  the IMF sends a row of blanks and reports success

`readimf` writes the request, checks the reply, marks the forecasts, and
returns a data frame. It also takes twelve of the old codes.

## How is this different from what already exists?

You can ask the IMF yourself. For growth in two countries that looks
like this:

``` r
# Without readimf
reply <- httr2::request("https://api.imf.org/external/sdmx/3.0/data/dataflow/IMF.RES/WEO/+") |>
  httr2::req_url_path_append("GBR+USA.NGDP_RPCH.*") |>
  httr2::req_url_query(attributes = "LATEST_ACTUAL_ANNUAL_DATA") |>
  httr2::req_headers(Accept = "application/vnd.sdmx.data+csv;version=2.0.0") |>
  httr2::req_perform()
raw <- read.csv(text = httr2::resp_body_string(reply))
# ... check that it is not a row of blanks, tidy the columns, and turn "2025" or
# "FY2025/26" into a mark for each year ...

# With readimf
growth <- imf_weo("NGDP_RPCH", c("GBR", "USA"))
```

Two other packages on CRAN use the same service, and both were updated
in December 2026:

- [imfapi](https://CRAN.R-project.org/package=imfapi) by Teal Insights
  lists databases and their codes, and downloads from any of them
- [imf.data](https://CRAN.R-project.org/package=imf.data) by Pedro
  Baltazar does the same. It can also show which codes a country has,
  and give you the IMF’s reply untouched

Both are good for exploring. `readimf` can download from any database
too, and adds functions for three things: forecasts that are marked as
such, past editions by date, and twelve series by their old codes. The
older [imfr](https://CRAN.R-project.org/package=imfr) left CRAN in 2022.

## Installation

``` r
install.packages("readimf")

# Or install the development version from GitHub
# install.packages("devtools")
devtools::install_github("charlescoverdale/readimf")
```

This page describes the development version. The [change
log](https://github.com/charlescoverdale/readimf/blob/main/NEWS.md)
lists what differs from the version on CRAN, where `imf_ifs("RAFA_USD")`
leaves out gold and forecasts are not marked.

## Examples

How is the world economy doing, and how much of that does anybody know?

### 1. Who has grown since the pandemic?

``` r
library(readimf)

growth <- imf_weo("NGDP_RPCH", c("USA", "CAN", "GBR", "DEU"), start = 2020)
growth$size <- ave(growth$value, growth$country, FUN = function(g) 100 * cumprod(1 + g / 100))

colours <- c(USA = "#1f4e79", GBR = "#c0504d", DEU = "#7f7f7f", CAN = "#d08a00")
par(mar = c(2.5, 4, 2.5, 7), las = 1, bty = "l")
plot(NULL, xlim = c(2019, 2031), ylim = c(85, 135), xaxs = "i", yaxs = "i", xlab = "", ylab = "2019 = 100")
for (k in names(colours)) {
  x <- growth[growth$country == k, ]
  lines(c(2019, x$period), c(100, x$size), lwd = 2, lty = "22", col = colours[k])
  lines(c(2019, x$period[!x$forecast]), c(100, x$size[!x$forecast]), lwd = 2, col = colours[k])
}
end <- growth[growth$period == 2031, ]
mtext(c(CAN = "Canada", DEU = "Germany", GBR = "United Kingdom", USA = "United States")[end$country],
      side = 4, at = end$size, line = 0.3, col = colours[end$country])
title("Size of the economy, after inflation. Dashed: IMF forecast", adj = 0, font.main = 1)
```

<img src="man/figures/README-growth-1.png" alt="Line chart of real GDP in the United States, Canada, United Kingdom and Germany, 2019 = 100, with the IMF's forecasts to 2031 as dashed lines" width="100%" />

By 2025 the US economy was 15.6 per cent larger than in 2019, the
Canadian 11.6 per cent, the British 5.4 per cent and the German 0.8 per
cent. The `forecast` column says where the line turns into dashes. It
comes from the IMF, not from today’s date, and differs between
countries.

### 2. How far off do the forecasts turn out to be?

The IMF keeps some past editions. Take what it said about 2025 in
October 2025, with under three months of the year left, and compare it
with the official figures that have come out since:

``` r
then <- imf_weo("NGDP_RPCH", start = 2025, end = 2025, vintage = "2025-10")
now  <- imf_weo("NGDP_RPCH", start = 2025, end = 2025)

both <- merge(then, now, by = "country", suffixes = c("_then", "_now"))
both <- subset(both, forecast_then & !forecast_now)     # a forecast then, official now
both$miss <- both$value_now - both$value_then
summary(abs(both$miss))
#>      Min.   1st Qu.    Median      Mean   3rd Qu.      Max. 
#>  0.006333  0.238326  0.573605  1.076499  1.343921 17.099535

big <- c("USA", "CHN", "DEU", "AUS", "JPN", "GBR", "FRA", "ITA", "BRA", "CAN")
x <- both[match(rev(big), both$country), ]
par(mar = c(4, 4, 2.5, 1), las = 1, bty = "l")
plot(NULL, xlim = c(0, 6), ylim = c(0.5, 10.5), yaxt = "n", xlab = "Growth in 2025, per cent", ylab = "")
axis(2, seq_along(big), x$country)
segments(x$value_then, seq_along(big), x$value_now, seq_along(big), col = "grey60")
points(x$value_then, seq_along(big), pch = 21, bg = "white", col = "#1f4e79", cex = 1.4)
points(x$value_now, seq_along(big), pch = 19, col = "#1f4e79", cex = 1.4)
legend("bottomright", c("Forecast, October 2025", "Official figure"), pch = c(21, 19),
       col = "#1f4e79", pt.cex = 1.4, inset = 0.02, bty = "n")
title("What the IMF expected, and what the statistics office reported", adj = 0, font.main = 1)
```

<img src="man/figures/README-errors-1.png" alt="Dot chart of growth in 2025 in ten large economies: the IMF's forecast of October 2025 and the official figure since" width="100%" />

These ten were all within three quarters of a point. For the typical
country the forecast missed by 0.6 percentage points. It missed by more
than one point for 46 of 139 (138 countries and the euro area), and 66
per cent of them grew faster than the IMF had expected. Not all of that
is the IMF’s doing: official figures are revised too.

### 3. Where is inflation highest?

``` r
inflation <- imf_cpi(measure = "inflation", start = 2026)
inflation <- inflation[!is.na(inflation$value), ]
latest <- inflation[!duplicated(inflation$country, fromLast = TRUE), ]   # last month of each

countries <- imf_codelist("CL_COUNTRY")
latest$name <- countries$label[match(latest$country, countries$code)]
latest <- as.data.frame(latest[order(-latest$value), c("name", "period", "value")])
head(latest, 8) |> print(row.names = FALSE)
#>                                 name   period     value
#>  Venezuela, República Bolivariana de 2026-M10 376.90324
#>            Iran, Islamic Republic of 2026-M10  88.65775
#>                            Argentina 2026-M11  31.89869
#>                               Rwanda 2026-M11  31.69845
#>                 Türkiye, Republic of 2026-M10  29.76873
#>                         Sierra Leone 2026-M11  19.67573
#>                               Malawi 2026-M09  19.38697
#>                              Lebanon 2026-M08  16.65650
```

Venezuela leads, with prices up 377 per cent on a year earlier. The
median of the 169 countries and areas with figures for 2026 is 4.3 per
cent. For the United Kingdom the IMF uses CPIH, which includes the
housing costs of owner occupiers, and not the CPI that makes the
headlines.

### 4. What happened to my old code?

`ENDA_XDC_USD_RATE` was the average exchange rate against the US dollar
in International Financial Statistics. It still works here:

``` r
imf_ifs("ENDA_XDC_USD_RATE", country = c("GBR", "JPN"), freq = "A", start = 2022, end = 2025)
#> IMF data: IMF.STA/ER
#> 8 rows, 2 countries or groups, 2022 to 2025
#>   country indicator type_of_transformation freq period       value
#> 1     GBR   XDC_USD                  PA_RT    A   2022   0.8113017
#> 2     GBR   XDC_USD                  PA_RT    A   2023   0.8045389
#> 3     GBR   XDC_USD                  PA_RT    A   2024   0.7824146
#> 4     GBR   XDC_USD                  PA_RT    A   2025   0.7594740
#> 5     JPN   XDC_USD                  PA_RT    A   2022 131.4981404
#> 6     JPN   XDC_USD                  PA_RT    A   2023 140.4911001
#> 7     JPN   XDC_USD                  PA_RT    A   2024 151.3662913
#> 8     JPN   XDC_USD                  PA_RT    A   2025 149.6579269
```

The [help
page](https://github.com/charlescoverdale/readimf/blob/main/man/imf_ifs.Rd)
of `imf_ifs()` has a table of the codes it knows, where each is now, and
what has changed.

### 5. What about everything else?

Find the database, see what its key is made of, and ask. Here is the
current account, the balance of what a country earns from and pays to
the rest of the world:

``` r
imf_search("^BOP ")
#>    id                      name  agency version
#> 1 BOP Balance of Payments (BOP) IMF.STA  21.0.0

imf_dimensions("BOP")
#>   position            dimension
#> 1        0              COUNTRY
#> 2        1 BOP_ACCOUNTING_ENTRY
#> 3        2            INDICATOR
#> 4        3                 UNIT
#> 5        4            FREQUENCY

imf_data("BOP", list(COUNTRY = c("DEU", "GBR"), INDICATOR = "CAB", UNIT = "USD", FREQUENCY = "A"),
         start = 2024, end = 2025)[c("country", "period", "value")]
#> IMF data
#> 4 rows, 2 countries or groups, 2024 to 2025
#>   country period         value
#> 1     DEU   2024  276159859965
#> 2     DEU   2025  224632916868
#> 3     GBR   2024 -107657598012
#> 4     GBR   2025 -121141614017
```

Values are in dollars, not billions, as in most of the IMF’s databases.
A few are in billions and the IMF’s reply does not always say so, so
check the size of a figure in a database that is new to you.

## Functions

### Data

| Function | What you get |
|----|----|
| `imf_weo()` | World Economic Outlook: history and forecasts, with the forecasts marked, and recent past editions |
| `imf_cpi()` | Consumer price index or inflation, by month, quarter or year |
| `imf_ifs()` | One of twelve series from International Financial Statistics, by its old code |
| `imf_data()` | Any other database |

### Finding things

| Function           | What you get                                     |
|--------------------|--------------------------------------------------|
| `imf_search()`     | Databases with a word in their name              |
| `imf_dataflows()`  | All databases, and the department that owns each |
| `imf_dimensions()` | What the key of a database is made of            |
| `imf_codelist()`   | The codes for countries, indicators and so on    |

### Good to know

- **Countries** have codes of three letters. Codes such as `G001` (the
  world) are groups, so leave them out before you add up
- **Forecasts.** `forecast` is `NA` for groups other than the euro area,
  for purchasing power parities, and for one year in countries that
  report by fiscal year, such as India. [The
  help](https://github.com/charlescoverdale/readimf/blob/main/man/imf_weo.Rd)
  explains why
- **Editions.** `attr(x, "imf_vintage")` says which edition of the World
  Economic Outlook you have. The IMF’s service had only two past ones,
  October 2025 and April 2026, when this page was made. Save each
  edition if you may want to compare later:
  `saveRDS(imf_weo(), "weo.rds")`
- **Price indices** have a different base year in each country, given in
  `reference_period`. Compare inflation, not the index
- **Old series can stop.** In `imf_ifs()`, interest rates, industrial
  production and unemployment are out of date for many countries. Look
  at the last period
- **Reserves** in `RAFA_USD` count gold at the value each country gives
  it, which can be far from the market price
- **Nothing is saved on your computer.** Every call asks the IMF, and
  data are revised without notice
- **Errors have names,** so a script can tell them apart:
  `readimf_no_data`, `readimf_http_error` (the IMF refused, or sent
  something else) and `readimf_offline_error`

## Academic references

- An, Z., Jalles, J. T. and Loungani, P. (2018). How well do economists
  forecast recessions? *International Finance*, 21(2), 100-121.
  [doi:10.1111/infi.12130](https://doi.org/10.1111/infi.12130).
  Forecasts for 63 countries from 1992 to 2014: they miss the size of a
  recession by a wide margin until the year is almost over, and private
  and official forecasters are equally bad at it.
- Celasun, O., Lee, J., Mrkaic, M. and Timmermann, A. (2021). An
  evaluation of World Economic Outlook growth forecasts, 2004-17. *IMF
  Working Papers*, 2021(216).
  [doi:10.5089/9781513587172.001](https://doi.org/10.5089/9781513587172.001).
  Finds little bias in the short run. Two to five years ahead, the
  forecasts tend to be too high.

## Related packages

| Package | What it adds |
|----|----|
| [readoecd](https://github.com/charlescoverdale/readoecd) | GDP, inflation, unemployment and tax revenue for the OECD’s 38 members |
| [comtrade](https://github.com/charlescoverdale/comtrade) | Trade between countries by product, from the United Nations |
| [readecb](https://github.com/charlescoverdale/readecb) | Data from the European Central Bank |
| [ons](https://github.com/charlescoverdale/ons) | UK statistics, including the headline CPI |
| [fred](https://github.com/charlescoverdale/fred) | US data from the Federal Reserve Bank of St. Louis |
| [debtkit](https://github.com/charlescoverdale/debtkit) | Projections of government debt |
| [WDI](https://CRAN.R-project.org/package=WDI) | The World Bank’s World Development Indicators |
| [rdbnomics](https://CRAN.R-project.org/package=rdbnomics) | Data from DBnomics, which has kept the last release of International Financial Statistics |

## Licence

The package is under the MIT licence. The data are © International
Monetary Fund, all rights reserved: read its
[terms](https://www.imf.org/external/terms.htm) before you publish them.
The IMF asks to be cited like this:

> International Monetary Fund. World Economic Outlook (WEO),
> <https://data.imf.org/en/datasets/IMF.RES:WEO>. Accessed on \[current
> date\].

This package is not made or endorsed by the IMF.

Please report problems at [GitHub
Issues](https://github.com/charlescoverdale/readimf/issues).

## Keywords

International Monetary Fund, IMF, World Economic Outlook, WEO, economic
forecasts, forecast errors, GDP growth, inflation, consumer prices,
exchange rates, International Financial Statistics, IFS, balance of
payments, SDMX
