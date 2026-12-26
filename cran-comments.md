# CRAN submission comments: readimf (development version)

Not yet submitted. To be completed at release.

## Reason for this submission

Bug fixes. One series was mapped to the wrong replacement, requests with no data
returned a row of missing values, and several documented options did not work.
Details in NEWS.md.

Examples that need the network are in `\donttest{}` and wrapped in `try()`. Tests
that need it are skipped on CRAN. The vignette is built in advance, so building it
needs no network.

## Downstream dependencies

None on CRAN.
