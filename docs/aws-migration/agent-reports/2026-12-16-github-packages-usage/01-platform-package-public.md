# 01 - @munaxa/platform made public (16 Dec 2026)

- Owner picked "Make them public" on the decision card (19:07 UTC). GitHub has no API to change a
  package's visibility, so the owner did it in the GitHub package settings.
- Scope: only `@munaxa/platform` (6.4 MB, behind almost all counted downloads). The other `@munaxa/*`
  packages are 10-43 kB each and stay private.
- Check (19:2x UTC) [V]: the package page https://github.com/orgs/munaxa/packages/npm/package/platform
  now loads for an anonymous visitor (version 1.8.0), while the still-private `@munaxa/types` page does
  not (not found). So `@munaxa/platform` is public.
- Effect: downloads of a public package are free with no limit, so the monthly 1 GB allowance should no
  longer fill up. Installs still use a GitHub token (GitHub npm registry rule); no app or workflow change.
- GitHub does not allow making a public package private again. Its source is already public in this
  repository and its fonts are IBM Plex (SIL Open Font License).
