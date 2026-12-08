---
title: Classification Workflow
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [classification, modeling, workflow, evaluation, tutorial]
sources:
  - raw/articles/legacy-classification-tutorial.md
  - raw/articles/legacy-quick-start.md
  - raw/articles/legacy-best-practices.md
  - raw/articles/legacy-faq.md
confidence: medium
---

# Classification Workflow

A tidyAML classification workflow predicts a categorical outcome. The outcome should be represented as a factor before modeling, and the recipe should express any required encoding, normalization, or other preprocessing. ^[raw/articles/legacy-classification-tutorial.md] ^[raw/articles/legacy-faq.md]

## Core steps

1. Convert and validate the outcome as a factor.
2. Inspect class balance and predictor types.
3. Create a recipe for the classification outcome.
4. Use `fast_classification()` with compatible parsnip functions and engines.
5. Extract class and probability predictions.
6. Evaluate with appropriate metrics and inspect a confusion matrix.

The classification tutorial uses a Titanic-derived example and demonstrates preparing categorical variables before calling `fast_classification()`. ^[raw/articles/legacy-quick-start.md]

## Practical cautions

Accuracy alone can hide poor minority-class performance. Consider sensitivity, specificity, precision, ROC AUC, class balance, and the operational cost of errors. The recipe and split strategy should be applied consistently across candidate models.

## Related concepts

- [[concepts/tidymodels-workflow]]
- [[concepts/model-generation]]
- [[concepts/prediction-extraction-evaluation]]
- [[concepts/production-best-practices]]
