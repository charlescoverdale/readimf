# Old IMF IFS codes and where the same series is now.
#
# Each row was fetched from the IMF and compared with the last IFS release, as
# archived by DBnomics (https://db.nomics.world/IMF/IFS), for the United Kingdom,
# the United States, Brazil and South Africa: see the live test in
# tests/testthat/test-live.R. PCPIPCH was never an IFS code (it is from the World
# Economic Outlook), and stays because readimf 0.1.0 offered it.
#
# {country} and {freq} are filled in by imf_ifs().
#
# Run from the package root: Rscript data-raw/ifs_crosswalk.R

rows <- list(
  c("PCPI_IX", "Consumer price index, all items", "CPI", "{country}.CPI._T.IX.{freq}",
    "Each country has its own base year. IFS had 2010 = 100."),
  c("PCPI_PC_CP_A_PT", "Consumer price inflation, percent change on a year earlier", "CPI",
    "{country}.CPI._T.YOY_PCH_PA_PT.{freq}", ""),
  c("PCPIPCH", "Consumer price inflation, percent change on a year earlier", "CPI",
    "{country}.CPI._T.YOY_PCH_PA_PT.{freq}", "Same as PCPI_PC_CP_A_PT. Not an IFS code."),
  c("ENDA_XDC_USD_RATE", "Exchange rate, domestic currency per US dollar, period average", "ER",
    "{country}.XDC_USD.PA_RT.{freq}", ""),
  c("ENDE_XDC_USD_RATE", "Exchange rate, domestic currency per US dollar, end of period", "ER",
    "{country}.XDC_USD.EOP_RT.{freq}", ""),
  c("FPOLM_PA", "Central bank policy rate, percent per annum", "MFS_IR",
    "{country}.MFS166_RT_PT_A_PT.{freq}", ""),
  c("FIMM_PA", "Money market rate, percent per annum", "MFS_IR",
    "{country}.MMRT_RT_PT_A_PT.{freq}", ""),
  c("FIDR_PA", "Deposit rate, percent per annum", "MFS_IR",
    "{country}.MFS135_RT_PT_A_PT.{freq}", ""),
  c("FILR_PA", "Lending rate, percent per annum", "MFS_IR",
    "{country}.MFS162_RT_PT_A_PT.{freq}", ""),
  c("RAFA_USD", "Official reserve assets, including gold, US dollars", "IL",
    "{country}.TRGNV_REVS.USD.{freq}", "In dollars. IFS had millions."),
  c("RAXG_USD", "Total reserves excluding gold, US dollars", "IL",
    "{country}.RXF11_REVS.USD.{freq}", "In dollars. IFS had millions."),
  c("AIP_IX", "Industrial production index", "PI", "{country}.IND.IX.{freq}",
    "Usually 2010 = 100; see reference_period."),
  c("LUR_PT", "Unemployment rate, percent", "LS", "{country}.U.PT.{freq}",
    "Some countries have quarters and no months.")
)
rows <- do.call(rbind, rows)
ifs_crosswalk <- data.frame(
  ifs_code = rows[, 1], description = rows[, 2], agency = "IMF.STA", dataflow = rows[, 3],
  key_template = rows[, 4], default_freq = "M", notes = rows[, 5]
)
save(ifs_crosswalk, file = "R/sysdata.rda", version = 2)
