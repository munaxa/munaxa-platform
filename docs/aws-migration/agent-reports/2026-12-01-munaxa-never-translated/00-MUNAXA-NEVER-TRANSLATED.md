# "Munaxa" is never translated: Docs, School, Control, Identity, Platform

Date: 1 Dec 2026. Thread: "Stop translating Munaxa in Docs". Repo-only change, nothing deployed, AWS untouched.

## Owner rule

Tamer, 1 Dec 2026: never translate the word "Munaxa". It stays "Munaxa" in Latin letters in every
language, including Arabic screens, emails and app names. Work was already handled in munaxa-work#86.

## What was found [V]

A scan of every tracked file (after removing Arabic diacritics) for any Arabic word that sounds like
"Munaxa" found six different spellings in use:

| Repo | Spellings | Where |
|---|---|---|
| munaxa-docs | مناخة, مُناخة | Arabic app name `مناخة للوثائق`, two sign-in strings, five Arabic email subjects |
| munaxa-school | مُناقسة, منكسا, منَخَة, مناكسة, مناخا | web Arabic catalogue (app name, welcome, sign-in, marketing subtitle, four sign-in lines), mobile app (brand and 6 sign-in messages), demo app name and demo school `أكاديمية مُناقسة`, PDF regression test footer, ARABIC_RENDERING.md example, content-design SMS example |
| munaxa-identity | مُناخة, منكسا | sign-in, SSO, organisation, password-recovery, signed-in pages and all Arabic emails |
| munaxa-platform | مناقسة | Storybook Arabic type sample |
| munaxa-control | none | clean |

## What changed

| PR | Merge commit | Change |
|---|---|---|
| [munaxa-docs#197](https://github.com/munaxa/munaxa-docs/pull/197) | `b071f25` | All Docs strings now say "Munaxa" / "Munaxa Docs". New `scripts/__tests__/brand-name.test.mjs` (runs in the existing CI `node --test scripts/__tests__/*.test.mjs` step) fails on any Arabic spelling in any tracked file; `docs/reports/` is skipped because past reports quote old screens. Also `--retry-all-errors` on the apt.postgresql.org key download in `.github/actions/postgres-client`, which failed twice on a reset connection during this PR's CI. |
| [munaxa-school#46](https://github.com/munaxa/munaxa-school/pull/46) | `afa5590` | Every School spelling above replaced by "Munaxa". New `scripts/brand-name.test.mjs`, run in CI as "Brand name · never translated". |
| [munaxa-platform#267](https://github.com/munaxa/munaxa-platform/pull/267) | this PR | Storybook sample `منصة مناقسة` now `منصة Munaxa`, plus this report. |
| munaxa-identity#53 (other thread) | open | Already replaces every Identity spelling with "Munaxa" and adds a negative assertion in `sign-in-page.test.ts`. Not touched here to avoid conflicts. |

The test pattern matches whole Arabic words م(و)ن(ا)[خ/ك/ق](س)[ا/ة/ه] with an optional ال/ل/ب/و/ف/لل
prefix, after dropping harakat and tatweel. It is unit-tested to catch all six spellings and to pass
ordinary words such as مناخ (climate), منافسة, مناقصة, مناسبة.

## Tests [V]

- Docs: brand-name test 2/2 on the branch; on old main it listed the 8 old strings. Full CI green
  (24/24 checks) on `50cb4b4` before merge.
- School: brand-name test 2/2; full CI green (JS/TS, Flutter, images, security scans).
- Platform: all required checks green.

## Notes

- Docs email templates are read from code at send time, so no data migration is needed.
- school#45 (other thread) changes the same four School sign-in lines to the same text; it now needs a
  merge of main into its branch to clear a one-block conflict in `ar.json`. That thread was told.
- Nothing is deployed by these merges. The new text reaches Testing with the next image roll.
