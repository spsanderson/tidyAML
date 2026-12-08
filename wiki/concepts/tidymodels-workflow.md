---
title: tidyAML and the tidymodels Workflow
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [tidymodels, workflow, modeling, evaluation]
sources:
  - raw/articles/legacy-package-overview.md
  - raw/articles/legacy-quick-start.md
  - raw/articles/legacy-best-practices.md
confidence: medium
---

# tidyAML and the tidymodels Workflow

The core tidyAML flow is: input data → recipe → model specifications → workflows → fitted workflows → predictions → evaluation and plots. Recipes handle preprocessing, parsnip describes models, workflows bind preprocessing to models, and yardstick can evaluate predictions. ^[raw/articles/legacy-package-overview.md] ^[raw/articles/legacy-quick-start.md]

## Typical sequence

1. Inspect and type the data.
2. Create a `recipes::recipe()` with the outcome and predictors.
3. Call `fast_regression()` or `fast_classification()` with selected functions and engines.
4. Extract predictions or fitted workflows.
5. Evaluate on the testing portion and inspect diagnostics.

The package's default fast functions use an `initial_split`-style workflow, but the split strategy and arguments are configurable. More demanding resampling and tuning workflows remain a direct tidymodels responsibility. ^[raw/articles/legacy-best-practices.md]

## Why the boundary matters

A recipe is part of the model pipeline, not an optional formatting step. Preprocessing must be defined in a way that can be applied consistently to training, testing, and future data. Model comparison is only meaningful when the data preparation and evaluation protocol are comparable across candidates.

## Related concepts

- [[concepts/model-generation]]
- [[concepts/prediction-extraction-evaluation]]
- [[concepts/regression-workflow]]
- [[concepts/classification-workflow]]
