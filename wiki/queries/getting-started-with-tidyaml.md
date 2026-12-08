---
title: Getting Started with tidyAML
created: 2026-12-08
updated: 2026-12-08
type: query
tags: [tutorial, package, dependencies, workflow]
sources:
  - raw/articles/legacy-installation-guide.md
  - raw/articles/legacy-your-first-model.md
  - raw/articles/legacy-quick-start.md
  - raw/articles/legacy-troubleshooting.md
confidence: medium
---

# Getting Started with tidyAML

## Short answer

Install tidyAML, load `recipes`, create a recipe for the outcome, call the appropriate fast modeling function, and inspect predictions on held-out data. For a numeric outcome use `fast_regression()`; for a categorical outcome use `fast_classification()`. ^[raw/articles/legacy-installation-guide.md] ^[raw/articles/legacy-quick-start.md]

## Minimal regression path

```r
install.packages("tidyAML")

library(tidyAML)
library(recipes)

rec_obj <- recipe(mpg ~ ., data = mtcars)
models <- fast_regression(
  .data = mtcars,
  .rec_obj = rec_obj,
  .parsnip_eng = c("lm", "glm")
)

predictions <- extract_wflw_pred(models)
plot_regression_predictions(predictions)
```

For a first run, keep the engine set small. Add optional engines only after confirming their packages are installed. ^[raw/articles/legacy-your-first-model.md] ^[raw/articles/legacy-troubleshooting.md]

## Next steps

- Read [[concepts/tidymodels-workflow]] before adding complex recipes.
- Use [[concepts/regression-workflow]] or [[concepts/classification-workflow]] for task-specific guidance.
- Review [[concepts/prediction-extraction-evaluation]] for metrics and diagnostics.
- Consult [[concepts/dependency-management]] when an engine is unavailable.

## Source note

This filed answer consolidates the existing installation, beginner, quick-start, and troubleshooting pages. The root-level pages remain available as the detailed compatibility documentation.
