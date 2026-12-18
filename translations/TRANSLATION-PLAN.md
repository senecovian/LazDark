# Translation expansion plan

This branch is reserved for expanding LazDark documentation translations while preserving all existing translations.

## Source of truth
- English: [README](../README.md), [Documentation](../DOCUMENTATION.md), [Compatibility](../PARITY.md).
- Existing: Simplified Chinese (zh-CN), Russian (ru), French (fr), German (de).
- Keep [CHANGELOG](../CHANGELOG.md) and [third-party notices](../THIRD-PARTY-NOTICES.md) in English only, as required by [AGENTS.md](../AGENTS.md).

## Translation conventions
- Add `README.<BCP47>.md`, `DOCUMENTATION.<BCP47>.md`, and `PARITY.<BCP47>.md` in this folder for each new locale.
- Do not translate Pascal symbols, identifiers, package/file names, command-line flags, code blocks, URLs or license names.
- Correct relative links from the translations folder, e.g. `../src/lazdark.pas`, `../DOCUMENTATION.md` and `../CHANGELOG.md`.
- Preserve Markdown headings, tables, links and fenced code. Use natural terminology and review with native speakers.
- Do not automatically overwrite existing translations.

## Proposed rollout
Start with locales missing from the repository, such as es, pt-BR, pt-PT, it, nl, pl, uk, tr, el, ja, ko, zh-TW, ar, hi, id, vi, th, cs, sv, fi, ro, hu, he and fa. Expand incrementally based on review capacity. There is no reliable way to provide human-reviewed translations for every language worldwide in one batch.

## Completion checklist
- All three documents translated per locale, without missing sections.
- Code blocks remain identical to their English equivalents.
- Internal and cross-document links resolve correctly.
- Language selection links are added only after the locale files exist.
- Native-speaker or technical review completed before announcing a translation as verified.

**Status:** Planning and conventions only; no new translated documents have yet been generated.
