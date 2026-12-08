# Wiki Schema

## Domain
The tidyAML R package: its AutoML design, tidymodels workflows, public API, supported modeling tasks, operational guidance, and repository documentation.

## Layers

- **Raw sources:** `raw/` contains immutable captures of the pre-existing wiki pages and repository metadata used during migration.
- **Curated wiki:** `entities/`, `concepts/`, `comparisons/`, and `queries/` contain concise, cross-linked knowledge pages.
- **Compatibility documentation:** Markdown files directly under `wiki/` are preserved as the existing GitHub-style documentation surface. They are source material and navigation views, not Layer 2 pages.

## Conventions

- File names use lowercase kebab-case with no spaces.
- Every Layer 2 page starts with YAML frontmatter.
- Every Layer 2 page has at least two outbound `[[wikilinks]]`.
- Updated pages must bump the `updated` date.
- Every Layer 2 page is listed in `index.md`.
- Every wiki action is recorded in `log.md`.
- Pages synthesizing three or more sources use `^[raw/articles/source-file.md]` provenance markers on source-specific paragraphs.
- The repository's `DESCRIPTION` file is authoritative for the package version. Older version statements in preserved legacy pages must be treated as historical or potentially stale.

## Frontmatter

```yaml
---
title: Page Title
created: YYYY-MM-DD
updated: YYYY-MM-DD
type: entity | concept | comparison | query | summary
tags: [from taxonomy below]
sources: [raw/articles/source-name.md]
confidence: high | medium | low
contested: true
contradictions: [other-page-slug]
---
```

`confidence`, `contested`, and `contradictions` are optional, but should be used when the source set is stale, version-sensitive, or internally inconsistent.

## Raw Source Frontmatter

```yaml
---
source_url: null
source_path: wiki/Source-File.md
ingested: YYYY-MM-DD
sha256: <sha256 of the body below the closing delimiter>
---
```

Raw sources are immutable after capture. Corrections belong in Layer 2 pages.

## Tag Taxonomy

- `package` — tidyAML package identity and metadata
- `automl` — automated machine learning concepts
- `tidymodels` — tidymodels ecosystem integration
- `workflow` — recipes, splits, workflows, and model flow
- `modeling` — model specifications and training
- `regression` — continuous-outcome modeling
- `classification` — categorical-outcome modeling
- `evaluation` — predictions, metrics, residuals, and validation
- `visualization` — plots and visual diagnostics
- `dependencies` — installation and package-engine management
- `engines` — parsnip functions and model engines
- `tutorial` — learning-oriented procedures
- `troubleshooting` — failures and recovery guidance
- `best-practices` — recommended modeling and production practices
- `comparison` — side-by-side tool or workflow analysis
- `contribution` — repository participation and maintenance
- `repository` — source layout, versioning, and project metadata

## Page Thresholds

- Create a page when a concept is central to one source or appears across multiple sources.
- Add new information to an existing page when the concept already has coverage.
- Do not create pages for passing mentions or isolated implementation details.
- Keep curated pages below roughly 200 lines; split deep dives when they grow beyond that size.
- Archive superseded pages under `_archive/` and update links and `index.md`.

## Migration Policy

- Preserve the existing root-level documentation so GitHub wiki links and README references continue to work.
- Use `raw/articles/legacy-*.md` for immutable captures of those preserved pages.
- Treat new Layer 2 pages as the maintained, cross-linked knowledge base.
- When legacy documentation conflicts with current repository metadata or code, record the discrepancy rather than silently overwriting it.

## Update Policy

When new information conflicts with existing content:

1. Check source dates and prefer newer repository metadata or code.
2. Record both claims when the conflict is meaningful.
3. Mark the affected page `contested: true` when user review is needed.
4. Add a `contradictions:` entry only when another curated page directly conflicts.
