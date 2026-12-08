---
source_url: null
source_path: DESCRIPTION
ingested: 2026-12-08
sha256: 4aef7cd0bbe7622ced18b9895b6eb8b9bec19fa8d96751d6adeb7eaae6628437
---

# Captured source: DESCRIPTION

Original repository content from `DESCRIPTION`.

Package: tidyAML
Title: Automatic Machine Learning with 'tidymodels'
Version: 0.0.8.9000
Authors@R: c(
    person("Steven","Sanderson", email = "spsanderson@gmail.com", role = c("aut","cre","cph"),
      comment = c(ORCID = "0009-0006-7661-8247"))
    )
Description: The goal of this package will be to provide a simple interface for automatic machine learning that fits the 'tidymodels' framework. The intention is to work for regression and classification problems with a simple verb framework.
License: MIT + file LICENSE
Encoding: UTF-8
Roxygen: list(markdown = TRUE)
URL: https://www.spsanderson.com/tidyAML/, https://github.com/spsanderson/tidyAML
BugReports: https://github.com/spsanderson/tidyAML/issues
Depends:
    parsnip,
    R (>= 4.1.0)
Suggests: 
    knitr,
    rmarkdown,
    stats,
    tibble,
    stringr,
    utils,
    multilevelmod,
    rules,
    poissonreg,
    censored,
    baguette,
    bonsai, 
    brulee,
    rstanarm,
    dbarts,
    kknn,
    ranger,
    randomForest, 
    LiblineaR,
    flexsurv,
    gee,
    glmnet,
    discrim,
    kernlab,
    klaR,
    mda,
    sda,
    sparsediscrim,
    testthat (>= 3.0.0),
    xgboost
VignetteBuilder: knitr
Imports: 
    recipes (>= 1.0.0),
    rlang (>= 0.4.11),
    purrr (>= 0.3.5),
    dplyr (>= 1.0.10),
    rsample (>= 1.1.0),
    workflows (>= 1.1.2),
    forcats,
    workflowsets,
    tidyr,
    broom,
    ggplot2,
    magrittr,
    tune (>= 1.3.0),
    withr,
    yardstick
Config/roxygen2/version: 8.1.2
Config/testthat/edition: 3