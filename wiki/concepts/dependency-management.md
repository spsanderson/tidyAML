---
title: Dependency and Engine Management
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [dependencies, engines, troubleshooting, package]
sources:
  - raw/articles/repository-description.md
  - raw/articles/legacy-installation-guide.md
  - raw/articles/legacy-function-reference-utilities.md
  - raw/articles/legacy-troubleshooting.md
confidence: medium
---

# Dependency and Engine Management

tidyAML has core imports for recipes, workflows, data manipulation, tuning, and evaluation, while many model engines are optional suggested packages. Selecting an engine therefore has two separate requirements: tidyAML must know how to build the model and the engine's R package must be installed. ^[raw/articles/repository-description.md] ^[raw/articles/legacy-installation-guide.md]

## Installation paths

- `install.packages("tidyAML")` installs the stable CRAN release.
- `devtools::install_github("spsanderson/tidyAML")` installs the development version.
- `core_packages()` lists core packages used by the package.
- `load_deps()` loads available dependencies.
- `install_deps()` helps install missing dependencies.

Optional engines mentioned in the documentation include `glmnet`, `ranger`, `xgboost`, `kknn`, `kernlab`, `randomForest`, `dbarts`, `rstanarm`, `baguette`, `bonsai`, `brulee`, and several specialized modeling packages. ^[raw/articles/legacy-function-reference-utilities.md]

## Failure handling

A missing engine package or unsupported specification can cause an individual model to fail while other candidates continue. Troubleshooting should identify the engine, install its package, and rerun a deliberately selected subset rather than immediately requesting every available model. ^[raw/articles/legacy-troubleshooting.md]

## Related concepts

- [[concepts/model-generation]]
- [[entities/tidyaml-package]]
- [[queries/getting-started-with-tidyaml]]
- [[comparisons/tidyaml-vs-alternatives]]
