# Changelog

All notable changes to `@munaxa/platform`. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the project follows
[Semantic Versioning](./VERSIONING.md).

## [1.11.1] — 2026-12-31

### Fixed

- **`CountUp` works where NumberFlow cannot run.** On the server, and in a test DOM where the
  NumberFlow element is not registered, `CountUp` now renders the plain formatted figure
  (`18,420.500 JOD`) and switches to the rolling number only in a browser. In 1.11.0 a re-render
  there threw `this.el?.willUpdate is not a function` (Docs' accessibility suite). Same look in
  the browser.

## [1.11.0] — 2026-12-31

### Changed

- **`CountUp` rolls its digits with NumberFlow** (owner, 31 Dec 2026: picked NumberFlow for the
  number cards, then asked for it in the shared kit). The first time a figure scrolls into view
  its digits roll up from 0; a new `value` then rolls only the digits that change. The value is
  in the server HTML and nothing moves under `prefers-reduced-motion`. Numbers are formatted with
  `Intl.NumberFormat` (`locales`, default `en-GB`, Western digits), so thousands are grouped.
  `separator` now takes `','` (default) or `''` (no grouping); `durationMs` is optional and, when
  given, sets the roll's length. New dependency `@number-flow/react` 0.6.2 (MIT).

## [1.10.1] — 2026-12-29

### Fixed

- **Work's dark logo is coloured, like School's** (owner, 29 Dec 2026). The `-on-dark` Work
  lockups (`wordmark`, `horizontal-lockup`, `stacked-lockup`) and the dark share card now draw
  the symbol and the word "work" in Work's `brand.color.light` (`#D27499`), with "munaxa." in
  white. The burgundy `#6E1E43` they wore before was barely visible on a dark ground. Work joins
  School in `LIFT_ON_DARK` in `scripts/import-brand-artwork.py`, so a later re-import keeps it.
  The light lockups and the symbol are unchanged.

## [1.10.0] — 2026-12-25

Work's mobile app gets a **new launcher icon**, and the platform is the one place it lives.
Nothing else changed.

### Added

- **`assets/work/app-icon/`**, picked by the owner on 25 Dec 2026: a white staff badge, tilted a
  little, hanging from a gold clip and lanyard that tilt with it, the maroon Munaxa M printed on the
  card and a maroon name strip below, on a maroon glow. Same file set as the School app icons:
  `icon.png` (1024, no alpha: iOS and the stores), `icon-dark.png` (iOS dark mode), and the Android
  adaptive layers `adaptive-background.png` / `adaptive-foreground.png` (432, the badge shrunk into
  the safe zone), each beside the SVG it is rendered from.
- **`scripts/work-app-icon/`**: `draw.py` writes the SVGs (rendered with
  `scripts/school-app-icons/render.mjs`, then `draw.py --optimize`). A test checks every file is
  there at its size.

## [1.9.0] — 2026-12-25

School's mobile apps get **one launcher icon each**, and the platform is the one place they live.
Nothing else changed.

### Added

- **`assets/school/app-icons/<app>/`** for `student`, `parent`, `teacher` and `driver`, picked by the
  owner on 25 Dec 2026: the white Munaxa M on a teal glow with one gold object (Student: the M's last
  stroke is a pencil that has written a gold line; Parent: a gold roof over the M; Teacher: the M in
  chalk on a board on an easel, with a gold star; Driver: the M on a road towards a gold location
  pin). Each folder has `icon.png` (1024, no alpha: iOS and the stores), `icon-dark.png` (iOS dark
  mode), and the Android adaptive layers `adaptive-background.png` / `adaptive-foreground.png`
  (432, the artwork shrunk into the safe zone), each beside the SVG it is rendered from.
- **`scripts/school-app-icons/`**: `draw.py` writes the SVGs, `render.mjs` renders them with
  Chromium, `draw.py --optimize` shrinks the PNGs. A test checks every file is there at its size.

## [1.8.0] — 2026-12-01

School's main colour is now **abyssal teal `#063F47`**, and the platform is the one place it is
defined. Nothing else changed for Group, Work or Docs.

### Changed

- **School palette** regenerated from `#063F47` (anchored at step 800, the same treatment as Work).
  `--primary` is `#063f47` with **white** `--primary-foreground` (11.60:1); `--primary-strong`,
  `--accent-foreground` and `--ring` are the brand itself (11.60:1 on white). Dark scheme:
  `--primary` `#669ba5` with ink text (5.5:1), `--primary-strong` `#8ab2b9` (8.35:1 on the dark page).
  Status `-strong` colours moved by a bit-value or two because they are re-measured against the new
  brand tints. `brand.ts` (`DEFAULT` `#063F47`, `light` `#669BA5`, `dark` `#062227`, gradient
  `#408590 → #063F47 → #062227`) follows.
- **School artwork** (`assets/school/**`: lockups, symbol, favicons, app icon, on-brand tile, share
  image) recoloured to `#063F47` with the coverage-preserving recolour of
  `scripts/import-brand-artwork.py`; geometry and the white/ink `munaxa.` wordmark are untouched.
  The on-dark lockups and the (dark) share image wear `brand.color.light` `#669BA5` instead: abyssal
  teal is 1.6:1 on the dark card and the mark disappeared. `import-brand-artwork.py` does this for
  any product in its new `LIFT_ON_DARK` set (School only); the symbol and icons keep `#063F47`.
- **School dark-scheme charts**: `--chart-1`/`--chart-2` lift to `#669ba5`/`#afc8cd` in `.dark` (new
  `liftOnDark` theme option in the generator), so the brand-led series stays visible on the dark page.

### Added

- **`palette.json` per theme**, exported as `@munaxa/platform/palettes/<id>.json`: the brand hex,
  the eleven-step ramp and every semantic role for light and dark, generated from the same run as
  `palette.css` (parsed out of it, so the two cannot disagree). For consumers that cannot read CSS
  custom properties: server-rendered pages such as Identity's sign-in, HTML email, PDF output and
  the Flutter apps.

## [1.7.0] — 2026-10-15

The Docs v2 design. Everything below is additive or a fix: no prop was removed or renamed, every new
prop defaults to the previous behaviour, and the other three themes render exactly as before except
where a fix below says otherwise.

### Added

- **The Docs page canvas.** `scripts/generate-palettes.mjs` takes an optional `canvas` per theme, and
  Docs sets it: `--background` is `#f3f5f2` in light, with cards, popovers and inputs still white on
  top. Every `-strong` text colour and the focus ring are now chosen against _both_ grounds, so the
  Docs status text darkened a step to stay AA on the canvas (`--success-strong` `#1c6e23`,
  `--warning-strong` `#a15000`, `--destructive-strong` `#bf0010`, `--info-strong` `#0064a5`). The
  palette test now measures every tint over the card as well as the page.
- **Docs typography.** `themes/docs/typography.css` sets IBM Plex Sans, IBM Plex Sans Arabic and IBM
  Plex Mono as `--font-body`/`--font-display`, `--font-arabic` and `--font-mono`, and opens the body
  leading for Arabic. The faces ship in `assets/docs/fonts/` (woff2, Latin and Arabic subsets, with
  the OFL), and `munaxa-sync-brand` now copies a `fonts/` bucket to `<public>/branding/<product>/fonts/`.
- **`Sidebar` `variant="flush"`** — a full-height rail that meets the top bar, separated by one
  border, instead of the floating card.
- **`SidebarNav` `variant="indicator"`** — the current page on a faint brand wash (`primary/5`, the one surface the palette guarantees a status badge on) with a 2px
  inline-start brand bar, a denser rhythm and `Overline` group headings; **`dividers`** draws a rule
  between groups.
- **`SidebarCollapseToggle`** — the desktop rail's collapse control for the top bar, the counterpart
  of `SidebarTrigger`.
- **`DataGrid` `onRowClick` and `activeRowId`** for master–detail screens (a click on a control inside
  the row is the control's, not the row's), and **`headerStyle="caps"`**.
- **`Overline`** — small spaced capitals labelling the group beneath them; no letter-spacing in RTL.
- **`StatCard` `variant="feature" | "compact"`**.
- **`Tabs` `variant="underline"`**, and `TabsList` accepts an `aria-label`.

### Fixed

- **`--radius` has a default (`0.5rem`).** The contract left it to each application, and an
  application that never declared it rendered every `rounded-sm/md/lg` square. An application that
  declares its own still wins.
- **Surfaces paint the card, not the page.** `DataGrid`'s scroll container gains `bg-card`, `StatCard`
  is `bg-card` rather than `bg-card/60`, and the selected pill tab is raised on `bg-card` rather than
  `bg-background`. Identical wherever the page is white; on a tinted canvas the old classes let the
  page show through.
- **`SidebarNav` group headings** drop their letter-spacing in RTL, where it broke Arabic joins.
- **`FileManager` grid**: a selected tile keeps its card and gains a ring, rather than a `primary/5`
  fill that replaced the card and dropped its metadata below AA on a tinted canvas.

## [1.6.1] — 2026-08-18

### Fixed

- **`TreeView`: a link-shaped item can activate itself again.** `onActivate` is documented as
  unnecessary for a navigation tree — _"the anchor is real"_ — and the key handler did not honour
  that: it called `preventDefault()` on Enter before checking whether anybody was listening, so the
  browser's own activation of the link was cancelled and the key was then handed to a callback that
  did not exist. An item that looked like a link and announced itself as one did nothing when a
  keyboard reached it, and a consumer had to pass `onActivate` and navigate programmatically to get
  a working folder tree — duplicating the `href` it had already rendered.

  Enter and Space are now cancelled only when a handler will act on them. A tree that supplies
  `onActivate` is unchanged: Enter still calls it, Space still calls it under `activateOnSpace`, and
  both are still cancelled so a selection control does not scroll the page underneath itself.
  `OrgChart` supplies one and is unaffected. Nothing else about the keyboard, the focus model, the
  ARIA or the direction mirroring moved.

  One nuance, stated rather than left to be found: a tree that sets `activateOnSpace` and supplies
  no `onActivate` no longer swallows Space. That combination configures an activation with nothing
  to activate, and suppressing a keystroke on its behalf was never a behaviour worth keeping.

  Two regression tests cover the arrangement the three existing activation tests could not, because
  each of them supplied a handler: Enter on an anchor with no `onActivate` now _activates the
  anchor_ — asserted as the click its default action produces, not as a flag on the event — and the
  keystroke is not cancelled.

## [1.6.0] — 2026-08-17

### Added

- **`TreeView` — the APG tree, as a set of destinations.** A hierarchy whose items are the
  product's own elements: `renderItem` receives `treeItemProps`, and whatever the product renders
  _is_ the treeitem. That is the point of the seam. A navigation tree needs real anchors — an
  `href`, a middle click, a context menu, a status-bar URL — and the alternative shape, a
  `role="treeitem"` wrapper around a focusable link, gives two tab stops per row and announces the
  focused element without the level, position or expanded state that make a tree a tree.

  The markup is flat: every visible item is a direct child of one `role="tree"` list and
  `aria-level`, `aria-setsize` and `aria-posinset` carry the structure. Nesting a `role="group"`
  under each parent is the shape a chart needs and the shape a navigation tree cannot have, because
  an anchor cannot contain the list of its own children.

  `aria-selected` and `aria-current` stay separate, and the API makes it hard to confuse them:
  `TreeView` emits `aria-selected` only when `selectedId` is given, never emits `aria-current` at
  all, and a navigation consumer marks its own links. Expansion is controlled or uncontrolled on
  the usual convention. Guides are `border-s` and off by default.

### Changed

- **`OrgChart` now runs on the extracted engine.** Its public API, its markup and its visual
  behaviour are unchanged; the expansion model, the visible-node walk, the keyboard, the direction
  mirroring and the ARIA arithmetic moved to `useTreeNavigation` and both components share them.
  `buildTree` is the same function under the same name.

  Two things did change inside it, both fixes the extraction forced into the open:

  - **The treeitem is now the focusable element.** `role="treeitem"` and the ARIA state were on the
    `<li>` while `tabindex` and the focus handler were on the box inside it, so a screen reader
    landing on that box was told nothing about the node's level, position or expanded state. They
    are on one element now, and the focus ring moved with them.
  - **Focus tracking ignores bubbled events.** React's `onFocus` is `focusin`, which bubbles, and
    in a nested tree the items are ancestors of one another — so focusing a leaf let every ancestor
    claim it and the arrow keys stopped moving. Guarded on `event.target === event.currentTarget`.

  Both were found by `OrgChart`'s own tests during the extraction, and those tests are unchanged.

## [1.5.2] — 2026-08-15

### Fixed

- **The calendar's month arrows did nothing.** The visible pane is driven by `cursor`, and an
  effect keeps the focused day on screen by pulling `cursor` back to the month `focused` sits in.
  The header arrows moved only `cursor`, so the effect undid the move on the very next commit:
  clicking _next_ set the pane to May while focus stayed on 15 April, focus read as behind the
  pane, and the cursor snapped back. Neither direction ever changed the month, from the moment the
  calendar opened on its selected day.

  For a product this makes every `DatePicker` single-month — a date outside the month the field
  opens on can only be typed, never picked. Reported from Munaxa School against a field whose
  value needed moving to another month.

  The arrows now carry the focused day along with the pane, which is what the effect is waiting
  for. DOM focus stays on the button rather than jumping into the grid, so the pointer keeps its
  place and a second click pages again.

  It survived a 48-case suite because every one of those cases paged with the keyboard, where
  `PageDown` moves `focused` and the pane follows by design. Nothing had ever clicked the button.
  Three cases now do: both directions on `Calendar`, repeated clicks on one arrow, and paging
  inside a `DatePicker` popover then selecting a day in the new month.

## [1.5.1] — 2026-08-15

Phase 8.22 opened the product's overlays in the running application for the first time. Every menu
in Munaxa Docs — 56 of 56, on every route — was hiding the entire application from assistive
technology while it was open, and had been since the menus were written.

### Fixed

- **An open menu no longer marks the rest of the page `aria-hidden`.** `DropdownMenu` and
  `ContextMenu` re-exported Radix's `Root` unchanged, and its `modal` default is `true`. A modal
  menu sets `aria-hidden="true"` on every other element in the document, so while a menu was open a
  screen reader was offered a page containing nothing but menu items — no heading, no landmarks, not
  even the control the menu belongs to. Nothing in the accessibility tree declared that state: the
  popup is `role="menu"` with no `aria-modal`, so what the DOM did and what the semantics said
  disagreed. axe reports it as `aria-hidden-focus` (serious), because the hidden subtree still held
  focusable elements — 25 of them on a typical Munaxa Docs screen.

  `Dialog` in this library is the contrast that settles which side was wrong: it declares
  `aria-modal="true"` and leaves the page alone, so it is coherent in both directions. The menus
  were claiming more than the dialogue does. `modal={false}` is also what the ARIA authoring
  practices describe for a menu button — the menu is a popup over a page that is still there.

  **What changes for a consumer.** The menu still opens, still closes on Escape and on an outside
  click, and still returns focus to its trigger. Two behaviours that came with modality are gone by
  design: focus is no longer trapped inside the menu (Tab now leaves it, as the menu-button pattern
  expects), and the body is no longer scroll-locked while it is open. The `modal` prop is unchanged
  and still accepted — a consumer that wants the previous behaviour passes `modal` explicitly.

## [1.5.0] — 2026-08-14

Phase 8.16 measured the dimensions nothing had ever looked at — the writing direction, the
parameterised routes, and a session with different permissions — and found them clean. What it did
find was that one moderate violation had been firing on **every page of Munaxa Docs, in both
themes, for three releases**, and that Phase 8.12 put it there.

### Added

- `Sidebar` gains **`railLabel`** (default `'Workspace'`), the accessible name for the rail's
  `navigation` landmark. Overridable for another language or a second rail, the same shape as
  `InspectorLayout`'s `inspectorLabel`.

### Fixed

- **The navigation rail was not a landmark, so the brand sat outside the landmark tree.** This
  element has now had three shapes and each answered a different measurement. It was an `<aside>` —
  an _unnamed_ `complementary`, which alongside `Split`'s unnamed inspector produced two entries a
  landmark list could not tell apart (`landmark-unique`, Phase 8.12). Phase 8.12 made it a `<div>`,
  which was right about the duplicate and wrong about what it left behind: the rail also holds the
  brand lockup, and with no landmark around it that content was outside the landmark tree entirely
  — `region`, one node on every route of the product, in both themes.

  Neither shape was correct. The rail is not complementary content and it is not structureless: it
  is the workspace's navigation column, holding the brand, the primary `<nav>` and a footer. It now
  says so, with a name. A landmark list reads "Workspace › Main" rather than an anonymous
  `complementary` or nothing at all.

  It stayed invisible for three releases because the two checks that could have caught it each
  looked elsewhere: the component matrix disables page-structure rules by design, and the
  application sweep filtered to critical and serious.

## [1.4.3] — 2026-08-14

Phase 8.15 swept the full axe ruleset over **every** Munaxa Docs route rather than the five its
suite sampled. `/admin/settings` — a screen no accessibility check had ever visited — was shipping
twelve controls with no accessible name at all, and the cause was in this package.

### Fixed

- **`Switch` and `Checkbox` ignored the `Field` labelling contract.** `Field` renders
  `<label htmlFor={controlId}>` and publishes `controlId` through context; `Input` and `Textarea`
  consumed it and these two did not. So the obvious composition —
  `<Field label="Value"><Switch … /></Field>` — rendered a label pointing at nothing and a
  `role="switch"` with **no accessible name**: `button-name`, which axe rates **critical**.
  Measured in a real browser on a real product screen: twelve of them, in both themes.

  The asymmetry was the defect rather than either control. Two of four form controls honoured the
  contract, so a correct-looking call site silently produced an unusable control — and the one
  product that noticed had been wiring `id`/`htmlFor` by hand in its own wrapper, which is a
  host-side patch for a gap that belongs here. Both now read the enclosing `Field` and pick up its
  id and its `aria-describedby`, exactly as `Input` does. Standalone use is unchanged: no `Field`,
  no generated id.

## [1.4.2] — 2026-08-14

Phase 8.14 measured the states the matrix actually lays out, rather than the components it renders.
The contrast matrix measures the **canonical** render — the story as a person meets it on arrival —
and exactly one story out of 106 was opened before axe ran. A census found 79 collapsed disclosure
nodes against 9 expanded ones: the _contents_ of almost every menu, popover, select and time list
had never been through a single rule. Opening the other 78 triggers found four defects in shared
components, one of them an outright keyboard failure.

### Fixed

- **`TimePicker`'s list could not be operated from the keyboard.** The popup contained zero tabbable
  elements, focus parked on a `tabindex="-1"` container, and eighty-five ArrowDown presses moved
  neither the selection nor a list scrolling 1 544px inside 224px — so anyone not using a mouse
  could open the times and then choose nothing but the one already chosen. WCAG 2.1.1. The
  component's own comment said the field above "_is_ the search box", which was the intent and not
  the behaviour: that field sits outside `Command`, so `cmdk` — which binds every key to its input —
  never saw it. The popup now carries the input `cmdk` binds to, visually hidden, so arrow keys move
  the active option, the list follows it, and Enter commits. Nothing visible changed.
- **`OrganizationSwitcher` and `NotificationMenu` owned no menu items.** Both wrapped their items in
  a `ScrollArea`, which put a role-less `div` between `role="menu"` and its contents. ARIA lets a
  menu own `menuitem`, `menuitemradio`, `menuitemcheckbox` and `group`, so the menu owned a generic
  element and no items at all — `aria-required-children`, which axe rates **critical**. The scroll
  is now on the menu itself.
- **`Combobox`, `MultiSelect` and `Autocomplete` put non-options inside their `listbox`.** The busy
  text, the empty text and `Autocomplete`'s footer sat directly inside `role="listbox"`, which may
  own only `option` and `group` — the same critical rule. An empty listbox is valid; a listbox
  holding only a message is not, because a presentational child is ignored and leaves it with no
  required children at all. All three now sit outside the list, and the busy state gained
  `aria-busy` and a polite live region, so arriving results are announced rather than silent.

### Changed

- A new **overlay pass** opens every collapsed disclosure trigger the matrix can find — 74 of them —
  and checks each opened layer both for ARIA validity and for whether a keyboard can reach the
  choices it offers. The second check exists because `TimePicker` passed every rule axe has while
  being unusable. The canonical 848 contrast and 848 keyboard combinations are unchanged, row for
  row.

## [1.4.1] — 2026-08-14

Phase 8.13 measured what the accessibility matrix was checking _against_, rather than what it was
checking. The matrix has reported "100 stories, 0 excluded" since Phase 8.5, and that is a fact about
stories: discovery reads Storybook's index, so a public component nobody wrote a story for is not
excluded and not skipped — it is invisible, and the run is green because it was never asked.
**Eighteen** renderable public exports were in that state, rendered by no story and by no other
component, so none of the 800 brand x scheme combinations had ever laid one out. Two real defects
were waiting there.

### Fixed

- **`Progress` shipped a progressbar with no accessible name.** With `label` omitted it rendered
  `role="progressbar"` and `aria-label={undefined}`, so a screen reader announced "progress bar, 40
  percent" and left a listener to guess what was at forty percent — WCAG 4.1.2, and true of every
  call site that took the prop's optionality at face value. `label` now defaults to `'Progress'`,
  matching `Breadcrumb`'s `label` and `InspectorLayout`'s `inspectorLabel`. Pass something specific
  wherever the surrounding text does not already say it.
- **`CommandSeparator` made every palette that used it an invalid listbox.** `CommandList` is a
  `role="listbox"`, ARIA lets a listbox own `option` and `group` and nothing else, and `cmdk` renders
  the separator as `role="separator"` directly inside it — `aria-required-children`, which axe rates
  **critical**, and which entitles a screen reader to disregard options it cannot account for. The
  divider is now `aria-hidden`; it carries no information a listener needs, and the groups it sits
  between are already named.

### Changed

- Six new stories bring all eighteen previously unrendered components into the accessibility matrix,
  which now runs **106 stories, 848 contrast and 848 keyboard combinations, 0 excluded**. The 800
  pre-existing rows are identical to 1.4.0 field by field.
- `ui/story-coverage.test.ts` fails when a public component is added with nothing rendering it, and
  fails just as loudly when its exemption list names something that is now rendered — so the gap
  cannot silently reopen.

## [1.4.0] — 2026-08-13

Phase 8.12 widened the accessibility matrix past colour contrast for the first time. From Phase 8.4
until now it ran exactly **one** axe rule across all 800 combinations; everything else axe knows went
unchecked for six phases. The full ruleset reported 221 findings, and once the page-structure rules
that no component-in-isolation can satisfy were set aside, three real defects remained. None of them
changes a pixel, which is why only a machine was ever going to find them.

### Added

- `InspectorLayout` gains **`inspectorLabel`** (default `'Inspector'`), the accessible name for the
  inspector's `complementary` landmark. Overridable for a screen with more than one inspector, or in
  any language other than English.

### Fixed

- **`Breadcrumb` announced nothing where it had collapsed crumbs.** The ellipsis carried its name in
  an `aria-label` on a `<span>` with no role, which ARIA prohibits — so assistive technology dropped
  it, and with the icon `aria-hidden` the collapsed levels were silent. A listener heard the first
  crumb, then the last two, with no hint that anything had been left out. The name is now real text.
- **`ScrollArea`'s viewport could not be reached from the keyboard.** A region that scrolls but
  cannot be focused leaves everything that overflowed unavailable to anyone not using a mouse —
  WCAG 2.1.1. The viewport is now a Tab stop, which is the remedy the rule itself names.
- **The shell emitted two nameless `complementary` landmarks.** The navigation rail wrapped its
  already-named `<nav>` in an unnamed `<aside>`, and `InspectorLayout` rendered another; a landmark
  list could not tell them apart. The rail is now a plain container — nobody navigating by landmark
  wants "complementary" wrapped around "navigation" — and the inspector carries a name.

Measured after, in the browser: **800 of 800 combinations clean** under the widened ruleset, and the
per-combination inventory is identical to 1.3.1 row by row, so nothing else moved.

## [1.3.1] — 2026-08-13

Phase 8.7 extends keyboard verification from two hand-picked assertions to the whole discovered
matrix — 100 stories × 4 brands × 2 schemes — with each story's contract derived from the DOM it
renders rather than from its title. One product defect came out of it.

### Fixed

- **`DataGrid` answered keystrokes aimed at controls inside its cells.** The grid's handler sits on
  the `<table>`, so a keypress on a row's action button bubbles to it — and it responded: Enter
  activated the row while `preventDefault()` stopped the button's own menu from opening. The same
  action worked with a mouse, which is the definition of a keyboard-only defect. Space selected the
  row instead of pressing the button, and the arrows moved the grid instead of the caret in a cell's
  text field. Keys now belong to whatever holds focus; Escape stays the grid's, because that is how
  a person gets back out of a cell's control to the cell itself.

  Measured on the files browser: the row action menu opened on a click and not on Enter, in all four
  brands and both schemes.

## [1.3.0] — 2026-08-12

Product branding becomes part of the platform. School, Work and Docs had authored palettes but no
artwork, and each product repository had grown its own logo component pointing at its own copy of
the files — three implementations of one rule, none of which could be checked.

### Added

- **`@munaxa/platform/brand`** — the typed product-brand registry, `BrandProvider`, `ProductLogo`,
  `ProductSwitcher` and the `brandIcons` / `brandOpenGraphImage` / `brandManifest` metadata
  helpers. A product declares itself once and every logo below reads that: `ProductLogo` has no
  `src`, so no screen can render one product's mark inside another by accident.
- **Approved artwork for all three products** under `assets/{school,work,docs}/` — horizontal,
  stacked and wordmark lockups in both colour schemes, the symbol, the descriptor lockup, favicons,
  app icons and a share image. Provenance and the permitted transformations are recorded in
  [`assets/README.md`](./assets/README.md).
- **`scripts/sync-brand-assets.mjs`**, published with the package, so a product's `prebuild` copies
  the artwork it needs into its own `public/` rather than committing a snapshot that goes stale.
- **`scripts/import-brand-artwork.py`**, the pipeline that produced the assets. Offline tooling
  outside the Node build, checked in because the artwork is _generated_: it must be re-run when
  the approved exports change **and** when a canonical colour changes, or a product ships a mark
  and a `--primary` that are two different colours.
- **A corporate identity with artwork.** `corporateBrand` carries the M in the corporate navy plus
  a favicon and an app icon, which corporate surfaces did not have. Deliberately no lockup: every
  lockup in the approved artwork sets a product word beneath `munaxa.`, so a corporate one would
  have to be composed, and composing a lockup is redrawing the logo.

### Changed

- **The artwork is recoloured to the palettes, not the other way round.** The approved exports
  arrived in colours that no longer match what this package ships — School's teal read `#049FA2`
  against a canonical `#00CFC1`, and Docs' mark came in two different greens depending on which
  file you opened. A logo whose teal disagrees with the `--primary` beside it makes the product
  look broken, so the mark now takes the platform's value: coverage is recovered per pixel in
  linear light and the canonical colour is laid back down at the same coverage, leaving alpha,
  silhouette, spacing and aspect ratio untouched.

**No palette changed.** `#2B3A67`, `#00CFC1`, `#6E1E43` and `#6B8E62` are exactly what they were;
the colour authority runs one way, from the palette to the artwork.

## [1.2.0] — 2026-08-11

Phase 8.6 closes the 25 accessibility failures Phase 8.5's full-matrix coverage exposed. All three
failure families had one architectural cause: the palette generator modelled only **solid,
un-composed** surfaces, and the components compose them.

### Added

- `--success-foreground`, `--warning-foreground`, `--info-foreground`, completing the fill family
  beside `primary` and `destructive`. Before them a component wanting a label on `bg-warning` had no
  promised colour and `Gantt` borrowed `text-background` — white on amber, **2.14:1**.

### Fixed

- **`bestFg` could return a failing foreground.** It returned the better of white and ink, which is
  not the same as one that passes; Phase 8.5 found `#E53935` + white at 4.23:1 chosen that way. The
  fill-foreground helper now returns `null` rather than a failing colour, and the fill is darkened
  only as far as needed for one of the two to clear it.
- **A tint over another tint was not modelled.** `DataGrid` marks a selected row with
  `bg-primary/5` and a status `Badge` inside it paints `bg-<tone>/15` on top, so its label sits two
  translucent layers above the page. The one-layer model passed at 4.50:1 and shipped **4.48:1**.
  The generator now holds every `-strong` token against that composition too.
- **`-strong` was computed from the brand's raw input rather than the fill the palette ships.** Where
  a fill is darkened so a foreground can clear it, `Badge` tints the shipped value — leaving
  `--info-strong` at 4.48:1 on a badge in a selected row. Caught by the palette test, which covers
  compositions no story yet renders.
- **`Gantt` washed its own label.** A full-height `bg-background/30` progress overlay put two
  different backgrounds under one run of text, measuring **3.63:1** in dark against a `#607760` no
  token holds. The wash is now a bottom strip; it still shows progress and no longer sits behind
  anything that has to be read.

Measured after, in the browser: **768 of 768 combinations pass** — 96 stories × 4 brands × 2 schemes,
zero excluded. The palette suite grows from 41 assertions to **81**, now covering composed surfaces
and every fill/foreground pairing.

The status fills themselves are unchanged apart from `--info` (`#0284C7` → `#007CBF`), the minimum
needed for a foreground to clear it. An earlier attempt that required one foreground to clear both a
fill and its washed form drove every status colour to near-black (`--success` `#2E7D32` → `#004D00`);
that is a brand redesign rather than an accessibility fix, and the composition belongs to the
component.

## [1.1.0] — 2026-08-11

Phase 8.4 gives the platform a real-browser accessibility path and then uses it. Every defect below
was found by rendering a component in Storybook under Chromium — none was visible to the unit suite,
which runs under happy-dom with `color-contrast` necessarily disabled.

### Added

- `--destructive-strong`, completing the status family. `success`, `warning` and `info` each had an
  AA-safe text form; `destructive` did not, so components pairing danger text with a danger tint had
  to reuse the fill and measured below AA.
- `test/a11y/` — a Storybook-driven accessibility harness with `color-contrast` **enabled**, plus
  `pnpm test:a11y`. It proves it can fail before its silence means anything: a deliberately
  low-contrast element is injected into a rendered story and axe is required to report it.
- Story coverage for three states that no story reached, so the platform could not measure them:
  calendar week numbers, a `Field` with `optionalLabel`, and outside-month days.

### Fixed

- **The status `-strong` tokens repeated the Phase 8.3 defect.** That phase fixed `--primary-strong`
  to be chosen against the tint it ships on and left `success`, `warning` and `info` on the old
  white-only rule, because the product it measured renders only the default `Badge` tone. Rendering
  every tone here showed all three failing. The rule is now shared by the whole family.
- **`Command` group headings** used `text-muted-foreground/70` at 10px — the same construction
  `SidebarNav` used before 1.0.1. Measured 2.79:1 light and 4.04:1 dark. Phase 8.3 could only call
  this "likely" because no consuming product imports `Command`.
- **`Calendar` outside-month days** used a 40% fade and measured **1.71:1** light, 2.15:1 dark. They
  are selectable dates, so the inactive-control exemption does not apply. The worst ratio found in
  this sequence.
- **`Calendar` week numbers**, **`Autocomplete` option descriptions** and **`Field`'s optional
  label** each faded the muted token: 2.79:1, 2.68:1 and 2.79:1 light respectively.
- **`Alert` descriptions** re-muted `text-muted-foreground` on a tone tint, measuring 4.31:1 on the
  danger tone. The box already sets `text-foreground`; the title stays distinct by weight.
- **Danger text across `Badge`, `Tag`, `ErrorState`, `StatCard`, the menus and the form/date error
  messages** now uses `--destructive-strong` rather than the raw fill.

Measured after, in the browser: Command headings 4.97:1 / 6.89:1; calendar week numbers and
outside-month days 4.97:1 / 7.44:1; autocomplete descriptions 4.60:1 / 5.99:1; the optional label
4.97:1 / 7.44:1; `Badge` default 5.93:1 / 5.65:1 and danger 4.67:1 / 5.74:1. Zero `color-contrast`
violations across 12 stories × 4 brands × 2 schemes.

`SidebarNav`'s Phase 8.2 correction was re-verified rather than assumed: 4.97:1 light, 6.89:1 dark.

## [1.0.2] — 2026-08-11

### Fixed

- `--primary-strong` was chosen against the page and shipped on a brand tint. The palette generator
  picked the first ramp step clearing 4.5:1 against white, but nothing pairs that token with white:
  `Badge` is `bg-primary/15 text-primary-strong`, `Avatar` and `Tag` are `bg-primary/10`. A tint of
  the brand over the page is darker than the page, so a value that only just clears white cannot
  clear the surface it actually ships on. Measured in a consuming product: a badge at **4.31:1** and
  an avatar at **4.16:1**, both under the 4.5:1 WCAG AA asks of text that size, while the token
  measured a comfortable 5.07:1 against white.

  The rule in `scripts/generate-palettes.mjs` now holds each candidate against the surfaces the
  design system pairs it with — a 15% tint over the page and a 10% tint over `--muted` — in both
  schemes, and the palettes are regenerated from it. Four values move, one per brand:

  | Theme  | Scheme | From      | To        |
  | ------ | ------ | --------- | --------- |
  | Docs   | light  | `#56774d` | `#43613c` |
  | School | light  | `#007c71` | `#005f56` |
  | Group  | dark   | `#7e93c9` | `#9babd5` |
  | Work   | dark   | `#d27499` | `#de95b0` |

  Every value remains a step on the brand's own generated ramp, so the scales stay perceptually
  even and a regeneration reproduces them exactly. No component changed, and no new token was added.

### Added

- `themes/palette.test.ts`, asserting the property on the generated output rather than snapshotting
  hex values — a snapshot would fail on every legitimate brand change and pass on this defect.

## [1.0.1] — 2026-08-11

### Fixed

- `SidebarNav` painted its navigation group titles with a fade of the muted token
  (`text-muted-foreground/70`). At the 10px the heading already uses, that measured 2.79:1 against
  the sidebar in the light theme and 4.19:1 in the dark one — both under the 4.5:1 WCAG AA asks of
  text this size. The titles now use the muted token at full strength, the same one the rail's
  resting items already use, measuring 4.97:1 and 6.89:1 on those surfaces. Nothing else about the
  heading changes: font, size, tracking, case, padding and the collapsed rule are untouched.

## [1.0.0] — 2026-07-30

First stable release. The public API described in [`VERSIONING.md`](./VERSIONING.md) is now under
the semantic-versioning contract.

This release marks stability; it is behaviourally identical to the final `0.x` build. The changes
below are release engineering, not new surface — no components were added and no APIs were
redesigned.

### Added

- `sideEffects: ["**/*.css"]` in `package.json`, so bundlers tree-shake unused components while
  still preserving the theme CSS.
- Storybook coverage for the last uncovered public components — `Card`, `Drawer`, `EmptyState`,
  `ErrorState`, `Pagination`, `Spinner`, `Tabs`, `Timeline`, the toast system and `Tooltip` — so
  every public component now has a story. All stories inherit the global dark-mode, RTL and
  accessibility controls.
- `VERSIONING.md`, `MIGRATION.md` and this changelog.

### Removed

- `class-variance-authority` from dependencies. It was declared but never imported; `Button` and
  the other variant-bearing components use a plain typed record, not `cva`.

### Baseline

The `1.0.0` component, token, theme and API surface is the reference point for all future migration
entries. Everything shipped in Phases 1–10 — the token system, the four themes, the 62-role theme
contract, the layout primitives, the application shell, the date engine, `DataGrid`, the chart
wrappers, and the enterprise workspace components — is included and stable.
