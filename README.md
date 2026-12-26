<!-- README.md is made from README.Rmd by vignettes/precompute.R. Edit README.Rmd. -->



# readimf
[![CRAN status](https://www.r-pkg.org/badges/version/readimf)](https://CRAN.R-project.org/package=readimf) [![CRAN downloads](https://cranlogs.r-pkg.org/badges/readimf)](https://CRAN.R-project.org/package=readimf) [![Total Downloads](https://cranlogs.r-pkg.org/badges/grand-total/readimf)](https://CRAN.R-project.org/package=readimf) [![Lifecycle: stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](https://lifecycle.r-lib.org/articles/stages.html#stable) [![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)

**readimf** brings International Monetary Fund data into R as tidy data frames, from the IMF's current service at [data.imf.org](https://data.imf.org). It has functions for the World Economic Outlook, consumer prices, trade between countries, reserve currencies, commodity prices and government finance, and one for everything else. It also finds the new home of series from International Financial Statistics (IFS), which the IMF retired in 2025.

```r
install.packages("readimf")
```

You don't need an account or a key.

## Quick start


``` r
library(readimf)

# GDP growth, with the IMF's forecasts
imf_weo("NGDP_RPCH", country = c("GBR", "USA"), start = 2024, end = 2028)
#> IMF data: IMF.RES/WEO
#> 10 rows, 2 countries or groups, 2024 to 2028
#>    country indicator freq period    value
#> 1      GBR NGDP_RPCH    A   2024 1.113908
#> 2      GBR NGDP_RPCH    A   2025 1.213274
#> 3      GBR NGDP_RPCH    A   2026 1.270191
#> 4      GBR NGDP_RPCH    A   2027 1.222045
#> 5      GBR NGDP_RPCH    A   2028 1.552202
#> 6      USA NGDP_RPCH    A   2024 2.951816
#> 7      USA NGDP_RPCH    A   2025 2.344098
#> 8      USA NGDP_RPCH    A   2026 2.327686
#> 9      USA NGDP_RPCH    A   2027 2.292985
#> 10     USA NGDP_RPCH    A   2028 2.056286
```

Every function returns one row per country and period, sorted, with the source printed at the top. Leave `country` out to get every country.

## Old IFS codes

If your code asks for series such as `PCPI_IX` or `ENDA_XDC_USD_RATE`, it stopped working when the IMF split IFS into separate databases. `imf_ifs()` takes the old code and fetches the same series from where it is now.


``` r
# Yen and pounds per dollar, average over the year
imf_ifs("ENDA_XDC_USD_RATE", country = c("JPN", "GBR"), freq = "A", start = 2023, end = 2025)
#> IMF data: IMF.STA/ER
#> 6 rows, 2 countries or groups, 2023 to 2025
#>   country indicator type_of_transformation freq period       value
#> 1     GBR   XDC_USD                  PA_RT    A   2023   0.8045389
#> 2     GBR   XDC_USD                  PA_RT    A   2024   0.7824146
#> 3     GBR   XDC_USD                  PA_RT    A   2025   0.7594740
#> 4     JPN   XDC_USD                  PA_RT    A   2023 140.4911001
#> 5     JPN   XDC_USD                  PA_RT    A   2024 151.3662913
#> 6     JPN   XDC_USD                  PA_RT    A   2025 149.6579269
```

`imf_ifs_map()` lists the codes it knows and what has changed:


``` r
imf_ifs_map()[, c("ifs_code", "dataflow", "notes")]
#>             ifs_code dataflow                                                   notes
#> 1            PCPI_IX      CPI Each country has its own base year. IFS had 2010 = 100.
#> 2    PCPI_PC_CP_A_PT      CPI                                                        
#> 3            PCPIPCH      CPI               Same as PCPI_PC_CP_A_PT. Not an IFS code.
#> 4  ENDA_XDC_USD_RATE       ER                                                        
#> 5  ENDE_XDC_USD_RATE       ER                                                        
#> 6           FPOLM_PA   MFS_IR                                                        
#> 7            FIMM_PA   MFS_IR                                                        
#> 8            FIDR_PA   MFS_IR                                                        
#> 9            FILR_PA   MFS_IR                                                        
#> 10          RAFA_USD       IL                           In dollars. IFS had millions.
#> 11          RAXG_USD       IL                           In dollars. IFS had millions.
#> 12            AIP_IX       PI               Usually 2010 = 100; see reference_period.
#> 13            LUR_PT       LS             Some countries have quarters and no months.
```

Each was compared with the last IFS release for the UK, the US, Brazil and South Africa.

## Main databases

| Function | What it returns |
|---|---|
| `imf_weo()` | World Economic Outlook: history and forecasts, and recent past editions |
| `imf_cpi()` | Consumer price index or inflation |
| `imf_dots()` | Goods trade between two countries |
| `imf_cofer()` | Currencies the world's reserves are held in |
| `imf_commodity()` | Commodity prices and indices |
| `imf_gfs()` | Government revenue or spending, by year |
| `imf_ifs()`, `imf_ifs_map()` | Series from the retired IFS database |


``` r
# Share of the world's reserves held in dollars and euros, percent
imf_cofer(c("USD", "EUR"), start = 2026)
#> IMF data: IMF.STA/COFER
#> 6 rows, 1 country or group, 2026-Q1 to 2026-Q3
#>   country indicator fxr_currency type_of_transformation freq  period    value
#> 1    G001     AFXRA       CI_EUR                SHRO_PT    Q 2026-Q1 20.04596
#> 2    G001     AFXRA       CI_EUR                SHRO_PT    Q 2026-Q2 20.64773
#> 3    G001     AFXRA       CI_EUR                SHRO_PT    Q 2026-Q3 20.60316
#> 4    G001     AFXRA       CI_USD                SHRO_PT    Q 2026-Q1 57.24052
#> 5    G001     AFXRA       CI_USD                SHRO_PT    Q 2026-Q2 56.81523
#> 6    G001     AFXRA       CI_USD                SHRO_PT    Q 2026-Q3 56.33200

# Brent crude, dollars a barrel
imf_commodity("POILBRE", measure = "usd", freq = "A", start = 2021, end = 2025)
#> IMF data: IMF.RES/PCPS
#> 5 rows, 1 country or group, 2021 to 2025
#>   country indicator data_transformation freq period    value
#> 1    G001   POILBRE                 USD    A   2021 70.83150
#> 2    G001   POILBRE                 USD    A   2022 98.99633
#> 3    G001   POILBRE                 USD    A   2023 82.32124
#> 4    G001   POILBRE                 USD    A   2024 79.91174
#> 5    G001   POILBRE                 USD    A   2025 68.32491
```

## Any other database

The IMF has more than 200 databases ("data flows"). Find one, see what its key is made of, then ask for it:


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

# UK current account in dollars. NULL means any value.
imf_data("BOP", list("GBR", NULL, "CAB", "USD", "A"), start = 2022)
#> IMF data: IMF.STA/BOP
#> 4 rows, 1 country or group, 2022 to 2025
#>   country bop_accounting_entry indicator unit freq period         value
#> 1     GBR              NETCD_T       CAB  USD    A   2022  -69315097972
#> 2     GBR              NETCD_T       CAB  USD    A   2023  -87603486263
#> 3     GBR              NETCD_T       CAB  USD    A   2024 -107657598012
#> 4     GBR              NETCD_T       CAB  USD    A   2025 -121141614017
```

`imf_codelist()` gives the codes for a dimension, and `imf_countries()` the country codes.

## Things to know

- **Units.** Values are in single units: dollars, not millions or billions.
- **Index levels.** Each country's consumer price index has its own base year, in the `reference_period` column. Compare inflation between countries, not levels.
- **UK inflation.** The IMF uses CPIH, not the headline CPI.
- **Forecasts.** The World Economic Outlook mixes history and forecasts, and doesn't mark where one ends.
- **Past editions.** The IMF's service keeps few of them. `imf_search("^WEO")` lists what it has.
- **Missing countries.** You get a warning that names any country with no data, and an error if there is none at all.

## Other packages

[`imfapi`](https://CRAN.R-project.org/package=imfapi) and [`imf.data`](https://CRAN.R-project.org/package=imf.data) also use the IMF's current service, and give general access to any database. readimf adds functions for the main databases and the IFS codes. The older [`imfr`](https://CRAN.R-project.org/package=imfr) was built for the IMF's previous service and left CRAN in 2022.

If you already have an IMF API key, put it in the `IMF_API_KEY` environment variable and readimf will send it. Everything on this page works without one.

More in the guide: `vignette("readimf")`.

## Related packages

| Package | Description |
|---|---|
| [`readoecd`](https://github.com/charlescoverdale/readoecd) | OECD international data |
| [`readecb`](https://github.com/charlescoverdale/readecb) | European Central Bank data |
| [`fred`](https://github.com/charlescoverdale/fred) | US Federal Reserve (FRED) data |
| [`boe`](https://github.com/charlescoverdale/boe) | Bank of England data |
| [`comtrade`](https://github.com/charlescoverdale/comtrade) | UN Comtrade international trade data |
| [`debtkit`](https://github.com/charlescoverdale/debtkit) | Debt sustainability analysis |
| [`nowcast`](https://github.com/charlescoverdale/nowcast) | Economic nowcasting (bridge equations) |

## Issues

Please report bugs or requests at <https://github.com/charlescoverdale/readimf/issues>.

## Attribution

`readimf` is an independent, open-source project. It is not affiliated with, endorsed by, or certified by the International Monetary Fund.

## Keywords

International Monetary Fund, IMF, World Economic Outlook, WEO, SDMX, International Financial Statistics, IFS, COFER, Direction of Trade, government finance, commodity prices, consumer prices, macroeconomic data, international data, R package
