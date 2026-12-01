# School's main colour is abyssal teal #063F47, defined once in the platform

Date: 1 Dec 2026. Thread "Make abyssal teal School's main colour". Owner request 09:16 UTC; owner approved publishing the design package (decision card, 09:30 UTC).

## Outcome

| Repo | PR | Merge commit | What |
| --- | --- | --- | --- |
| munaxa-platform | #270 | `fa0fd92` | School palette regenerated from `#063F47`; School artwork recoloured; new `@munaxa/platform/palettes/<id>.json`; new dispatch-only `release-design.yml` |
| munaxa-platform | release run 46626093019 | from `fa0fd92` | `@munaxa/platform` **1.8.0 published** to GitHub Packages (shasum `3d33ae45f708e8e4af53c30d740fa63d6ceb1c60`) |
| munaxa-identity | #54 | `a221bc3` | Sign-in pages' School look generated from the platform palette (dev dependency only), School lockups regenerated |
| munaxa-school | #47 | `e587509` | Admin and demo on platform ^1.8.0; emails, PDFs and the Flutter app take colours from the platform via a generated file checked in CI; mobile logos from platform artwork |

Nothing was deployed by this thread. Testing gets the change with the next combined image pin (handed to the thread "Let Docs sign in with Munaxa").

## Single source of truth

- `packages/platform/scripts/generate-palettes.mjs` holds the School brand hex. Everything else is generated: `themes/school/palette.css` (web apps), `brand.ts` (email/OG), and `palette.json` (servers, PDFs, Flutter).
- Web apps (School admin, demo) import `@munaxa/theme/css/school` and copy artwork with `munaxa-sync-brand`: no colour in their code.
- School API (emails, PDFs) and Flutter: `scripts/sync-brand.mjs` generates `apps/api/src/branding/school-palette.generated.ts`, `apps/mobile/lib/core/theme/school_palette.dart` and the mobile logos from the installed package. CI step "Brand files match the platform" fails on drift.
- Identity: `apps/api/scripts/sync-product-look.mjs` generates `src/ui/product-look.generated.ts`; CI step "Product colours match the platform". Work and Docs sign-in colours are still hand-written in `layout.ts` (out of scope).
- Control: no School colour anywhere (checked).

## Colours and contrast (WCAG AA)

| Use | Light | Dark |
| --- | --- | --- |
| Fill (buttons) | `#063F47`, white text 11.60:1 | `#669BA5`, ink text 5.74:1 |
| Text / links (`--primary-strong`) | `#063F47`, 11.60:1 on white | `#8AB2B9`, 8.35:1 on the dark page |
| Focus ring | `#063F47` | `#669BA5` |
| Tint (`--accent`) | `#F2F8F9`, brand text 10.81:1 | neutral |
| Charts series 1/2 | `#063F47` / `#669BA5` | `#669BA5` / `#AFC8CD` (lifted, see below) |

Platform CI "Accessibility · contrast and keyboard, every story, four brands, light and dark" passed on #270.

## Decisions taken in the thread

- **Dark grounds.** Abyssal teal is 1.6:1 on the dark card, so the School mark disappeared in dark mode. The on-dark lockups, the dark share image and dark-scheme charts use the lighter brand step `#669BA5` (generator option `liftOnDark`, artwork script `LIFT_ON_DARK`, School only). Work keeps its old behaviour.
- **Publishing.** Product repos install the platform from the registry, so a new version was needed. `release.yml` (13 lockstep security packages) was left untouched; `release-design.yml` publishes only `@munaxa/platform`, only from main, by hand.
- **Lockfiles.** This session has no registry read token, so a temporary workflow on each PR branch ran `pnpm install --lockfile-only` with the repo's package token, committed the lockfile, and was deleted in the next commit (never on main).

## Not done / follow-ups

- Flutter launcher icons (Android/iOS icon sets) still show the old mark; regenerating them needs `flutter_launcher_icons` on a machine with Flutter.
- Work and Docs sign-in colours could move to the same generated file (add them to `PRODUCTS` in `sync-product-look.mjs`).
- No independent security review was run (colour and build tooling only; the new publish workflow mirrors `release.yml`'s main-only, dispatch-only guard).

## Before / after

School screen preview (left before, right after): `compare-school-light.png`, `compare-school-dark.png`.
Sign-in page for School (left before, right after): `compare-signin-light.png`, `compare-signin-dark.png`; Arabic: `identity-after-ar-light.png`.
