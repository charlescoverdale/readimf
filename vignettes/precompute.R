# The guide and the README need the IMF's service, which R CMD check must not
# depend on. So they are run here, by hand, and the results are committed. After
# changing the .orig file or README.Rmd, or for new data, run from the package root:
#
#   Rscript vignettes/precompute.R
#
# Then read the results: text about the numbers may need changing too.

pkgload::load_all(".", quiet = TRUE, helpers = FALSE)
options(httr2_progress = FALSE)

old <- setwd("vignettes")
knitr::knit("readimf.Rmd.orig", "readimf.Rmd", quiet = TRUE, envir = new.env(parent = globalenv()))
setwd(old)
knitr::knit("README.Rmd", "README.md", quiet = TRUE, envir = new.env(parent = globalenv()))
