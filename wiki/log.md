# Wiki Log

> Chronological record of llm-wiki actions. Append-only.
> Format: `## [YYYY-MM-DD] action | subject`
> Actions: ingest, update, query, lint, create, archive, delete, migrate

## [2026-12-08] create | llm-wiki structure added to the existing tidyAML wiki
- Domain: tidyAML repository documentation and package knowledge.
- Added `SCHEMA.md`, `index.md`, and this `log.md`.
- Added Layer 2 directories: `entities/`, `concepts/`, `comparisons/`, and `queries/`.
- Added raw-source directories: `raw/articles/`, `raw/papers/`, `raw/transcripts/`, and `raw/assets/`.
- Preserved all existing root-level documentation pages for compatibility.

## [2026-12-08] migrate | existing wiki documentation captured as raw sources
- Captured the existing root-level wiki pages and repository metadata under `raw/articles/` with SHA-256 body hashes.
- Created curated pages for the package, AutoML, tidymodels workflows, model generation, regression, classification, evaluation, dependencies, best practices, comparisons, and getting started.
- Linked the curated pages through `index.md` and cross-references.

## [2026-12-08] update | legacy navigation
- Added links from `Home.md` and `README.md` to the curated index, schema, and migration log.

## [2026-12-08] update | compatibility links
- Added compatibility bridge pages for advanced custom models, splits, tuning, and multi-model comparison.
- Replaced the obsolete `Related-Page.md` link in `Contributing.md` with the curated knowledge-base index.

## [2026-12-08] lint | migration validation
- Validated 11 curated pages for required frontmatter, allowed tags, index coverage, outbound links, and page size.
- Found no broken wikilinks, orphan curated pages, missing raw sources, or SHA-256 mismatches.
- Checked root-level Markdown links; all resolved.
