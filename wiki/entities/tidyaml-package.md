---
title: tidyAML Package
created: 2026-12-08
updated: 2026-12-08
type: entity
tags: [package, automl, tidymodels, repository]
sources:
  - raw/articles/repository-description.md
  - raw/articles/repository-readme.md
  - raw/articles/legacy-package-overview.md
  - raw/articles/legacy-home.md
confidence: medium
contested: true
---

# tidyAML Package

`tidyAML` is an R package that brings automated machine learning to the tidymodels ecosystem. Its central interface generates, fits, and exposes multiple parsnip-based workflows while keeping recipes, workflows, resampling, and evaluation in familiar tidymodels forms. ^[raw/articles/repository-readme.md] ^[raw/articles/legacy-package-overview.md]

## Identity and scope

The repository describes tidyAML as an experimental package for regression and classification, with a focus on simple verb-style functions, graceful handling of unavailable model engines, and no Java runtime requirement. ^[raw/articles/repository-description.md] ^[raw/articles/legacy-home.md]

The current repository version is `0.0.8.9000` in `DESCRIPTION`. Several preserved documentation pages still state `0.0.6` or `0.0.6.9000`; those statements are retained as historical documentation but should not override the package metadata. ^[raw/articles/repository-description.md] ^[raw/articles/legacy-package-overview.md]

## Main relationships

- [[concepts/automated-machine-learning]] — the problem space tidyAML addresses.
- [[concepts/tidymodels-workflow]] — the ecosystem and execution model.
- [[concepts/model-generation]] — the main model-building interface.
- [[comparisons/tidyaml-vs-alternatives]] — positioning relative to other tools.

## Maintenance note

This page is marked contested because the legacy documentation and current package metadata disagree on version information. The discrepancy should be resolved in the user-facing documentation during a future documentation pass.
