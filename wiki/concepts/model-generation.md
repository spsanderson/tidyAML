---
title: Model Generation and Specification Tables
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [modeling, engines, workflow, automl]
sources:
  - raw/articles/legacy-package-overview.md
  - raw/articles/legacy-function-reference-model-generators.md
  - raw/articles/legacy-supported-models.md
confidence: medium
---

# Model Generation and Specification Tables

tidyAML separates model specification from workflow fitting. Specification-table helpers enumerate compatible parsnip functions and engines; the fast modeling functions then turn selected specifications into fitted workflows and prediction-bearing model tables. ^[raw/articles/legacy-package-overview.md] ^[raw/articles/legacy-function-reference-model-generators.md]

## Main interfaces

- `fast_regression()` generates and fits models for continuous outcomes.
- `fast_classification()` generates and fits models for categorical outcomes.
- `create_model_spec()` creates model specifications without fitting them.
- `fast_regression_parsnip_spec_tbl()` and `fast_classification_parsnip_spec_tbl()` expose filtered specification tables.

The `.parsnip_fns` and `.parsnip_eng` arguments can be narrowed to avoid blindly training every available combination. The default all-model behavior is convenient for exploration but may be expensive or produce avoidable engine failures. ^[raw/articles/legacy-supported-models.md]

## Output model table

The documented model-table columns include a model identifier, parsnip engine and mode, model function, model specification, workflow, fitted workflow, and prediction workflow. Downstream extractors operate on these retained components.

## Related concepts

- [[concepts/tidymodels-workflow]]
- [[concepts/dependency-management]]
- [[concepts/prediction-extraction-evaluation]]
- [[concepts/regression-workflow]]
