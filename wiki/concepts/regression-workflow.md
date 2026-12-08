---
title: Regression Workflow
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [regression, modeling, workflow, evaluation, tutorial]
sources:
  - raw/articles/legacy-regression-tutorial.md
  - raw/articles/legacy-quick-start.md
  - raw/articles/legacy-your-first-model.md
  - raw/articles/legacy-best-practices.md
confidence: medium
---

# Regression Workflow

A tidyAML regression workflow predicts a numeric outcome. The usual starting point is a recipe such as `recipe(mpg ~ ., data = mtcars)`, followed by `fast_regression()` with one or more compatible parsnip engines. ^[raw/articles/legacy-regression-tutorial.md] ^[raw/articles/legacy-your-first-model.md]

## Core steps

1. Confirm that the outcome is numeric and inspect missing values and predictors.
2. Build a recipe and add preprocessing only when justified by the data and model family.
3. Start with a small baseline set such as `lm` or `glm`.
4. Extract held-out predictions with `extract_wflw_pred()`.
5. Compare metrics such as RMSE, MAE, and R-squared on testing data.
6. Inspect residuals with `extract_regression_residuals()` and `plot_regression_residuals()`.

The legacy tutorials use `mtcars` to demonstrate the complete path from recipe through prediction and visualization. ^[raw/articles/legacy-quick-start.md]

## Interpretation and validation

Residual plots should be checked for systematic patterns, funneling, and influential outliers. A lower training error is not enough evidence of a better model; the testing or resampled evaluation protocol should drive comparison. ^[raw/articles/legacy-best-practices.md]

## Related concepts

- [[concepts/tidymodels-workflow]]
- [[concepts/model-generation]]
- [[concepts/prediction-extraction-evaluation]]
- [[concepts/production-best-practices]]
