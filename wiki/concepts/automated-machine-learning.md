---
title: Automated Machine Learning in tidyAML
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [automl, package, modeling, tidymodels]
sources:
  - raw/articles/legacy-home.md
  - raw/articles/legacy-package-overview.md
  - raw/articles/repository-readme.md
confidence: medium
---

# Automated Machine Learning in tidyAML

Automated machine learning (AutoML) here means reducing repetitive model-selection and workflow-construction work while leaving the data, recipe, modeling framework, and evaluation artifacts visible to the user. tidyAML focuses on generating multiple model specifications and fitting them through tidymodels rather than hiding the workflow behind a separate runtime. ^[raw/articles/legacy-home.md] ^[raw/articles/legacy-package-overview.md]

## What tidyAML automates

- Building model specifications across selected parsnip functions and engines.
- Creating workflows that combine a recipe with a model specification.
- Fitting multiple workflows and retaining fitted objects and predictions.
- Exposing predictions and diagnostics for comparison.

These operations are intentionally composable with ordinary tidymodels code, so AutoML is an acceleration layer rather than a replacement for domain-specific data preparation or validation. ^[raw/articles/repository-readme.md]

## What remains the user's responsibility

Users still need to define the outcome, understand the data, choose an appropriate recipe, select useful engines, evaluate on held-out data, and decide whether a model is suitable for deployment. The [[concepts/production-best-practices]] page describes those decisions.

## Related concepts

- [[entities/tidyaml-package]]
- [[concepts/tidymodels-workflow]]
- [[concepts/model-generation]]
- [[comparisons/tidyaml-vs-alternatives]]
