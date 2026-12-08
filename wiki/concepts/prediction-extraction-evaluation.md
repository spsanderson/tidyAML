---
title: Prediction Extraction and Evaluation
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [evaluation, visualization, workflow, regression, classification]
sources:
  - raw/articles/legacy-function-reference-extractors.md
  - raw/articles/legacy-function-reference-plotting.md
  - raw/articles/legacy-quick-start.md
  - raw/articles/legacy-best-practices.md
confidence: medium
---

# Prediction Extraction and Evaluation

tidyAML keeps workflow components in its model tables and provides extractors so users can evaluate results without reaching into each nested object manually. `extract_wflw_pred()` is the primary path for collecting actual and predicted values across selected model IDs. ^[raw/articles/legacy-function-reference-extractors.md] ^[raw/articles/legacy-quick-start.md]

## Useful extractors

- `extract_wflw_pred()` returns prediction data for selected models.
- `extract_wflw()` returns workflow objects.
- `extract_wflw_fit()` returns fitted workflow objects.
- `extract_model_spec()` returns model specifications.
- `extract_regression_residuals()` returns regression residual data.
- `extract_tunable_params()` exposes tunable parameters from model specifications.

The plotting helpers build on the extracted prediction data: `plot_regression_predictions()` compares actual and predicted values, while `plot_regression_residuals()` supports residual diagnostics. ^[raw/articles/legacy-function-reference-plotting.md]

## Evaluation discipline

Filter to testing data when estimating generalization performance. Use metrics appropriate to the task, compare models under the same split or resampling procedure, and inspect visual diagnostics instead of relying on a single score. ^[raw/articles/legacy-best-practices.md]

## Related concepts

- [[concepts/regression-workflow]]
- [[concepts/classification-workflow]]
- [[concepts/tidymodels-workflow]]
- [[concepts/production-best-practices]]
