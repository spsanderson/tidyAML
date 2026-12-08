---
title: tidyAML Best Practices
created: 2026-12-08
updated: 2026-12-08
type: concept
tags: [best-practices, evaluation, workflow, modeling, tutorial]
sources:
  - raw/articles/legacy-best-practices.md
  - raw/articles/legacy-faq.md
  - raw/articles/legacy-troubleshooting.md
confidence: medium
---

# tidyAML Best Practices

Use tidyAML to make model comparison systematic, not to remove the need for modeling judgment. Begin with a clear prediction goal and baseline, inspect the data, select a manageable set of candidate engines, and add preprocessing or complexity incrementally. ^[raw/articles/legacy-best-practices.md]

## Recommended workflow

- Keep the recipe modular and appropriate for the model family.
- Prefer a small, interpretable baseline before expanding the search.
- Evaluate on held-out or resampled data, not only on training data.
- Check residuals for regression and class-specific performance for classification.
- Record data, target, features, engines, metrics, and training versions.
- Save the fitted workflow and the code needed to reproduce it.

For small datasets, the legacy guidance recommends using tidymodels resampling directly when cross-validation is needed; tidyAML's fast functions should not be treated as a substitute for every validation design. ^[raw/articles/legacy-best-practices.md]

## Performance and reliability

Training every available function-engine combination can be slow and increases the chance of missing optional dependencies. Limit `.parsnip_fns` and `.parsnip_eng`, test on a sample during exploration, and expand only when the initial results justify it. ^[raw/articles/legacy-faq.md] ^[raw/articles/legacy-troubleshooting.md]

## Related concepts

- [[concepts/tidymodels-workflow]]
- [[concepts/prediction-extraction-evaluation]]
- [[concepts/regression-workflow]]
- [[concepts/classification-workflow]]
