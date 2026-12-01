import { ramp, toLch, fromLch } from './color-ramp.mjs';
import { writeFileSync, mkdirSync } from 'node:fs';

const OUT = process.argv[2];

/* Shared neutral ramp — greyscale is product-agnostic, so all four themes share it. */
const NEUTRAL = {
  50: '#FAFBFC',
  100: '#F2F4F7',
  200: '#E4E7EC',
  300: '#D0D5DD',
  400: '#98A2B3',
  500: '#667085',
  600: '#475467',
  700: '#344054',
  800: '#1D2939',
  900: '#101828',
  950: '#0A0F1A',
};

/* Relative luminance / WCAG contrast, for picking a legible foreground. */
const lin = (c) => (c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
const lum = (hex) => {
  const [r, g, b] = [0, 2, 4].map((i) => lin(parseInt(hex.slice(1 + i, 3 + i), 16) / 255));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const contrast = (a, b) => {
  const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p);
  return (x + 0.05) / (y + 0.05);
};
const bestFg = (bg, cands) => cands.map((c) => [contrast(bg, c), c]).sort((a, b) => b[0] - a[0])[0];
const rgbChannels = (hex) => [0, 2, 4].map((i) => parseInt(hex.slice(1 + i, 3 + i), 16)).join(' ');

const THEMES = [
  {
    id: 'group',
    name: 'Group',
    anchor: 800,
    brand: '#2B3A67',
    gradient: ['#2B3A67', '#5768AB'],
    semantic: { success: '#22C55E', warning: '#F59E0B', error: '#EF4444', info: '#0EA5E9' },
    description: 'Deep slate-blue corporate brand — the group-level identity.',
  },
  {
    id: 'school',
    name: 'School',
    anchor: 800,
    brand: '#063F47',
    gradient: ['#063F47', '#408590'],
    semantic: { success: '#22C55E', warning: '#F59E0B', error: '#EF4444', info: '#0EA5E9' },
    description: 'Abyssal teal brand for the education platform.',
    /*
     * Abyssal teal is 1.6:1 on the dark page, so in the dark scheme the brand-led chart series
     * lift to the dark fill and a light step instead of disappearing into the ground. The artwork
     * makes the same exception (LIFT_ON_DARK in scripts/import-brand-artwork.py).
     */
    liftOnDark: true,
  },
  {
    id: 'work',
    name: 'Work',
    anchor: 800,
    brand: '#6E1E43',
    gradient: ['#6E1E43', '#B44F73'],
    semantic: { success: '#22C55E', warning: '#F59E0B', error: '#EF4444', info: '#0EA5E9' },
    description: 'Raspberry brand for the human-capital platform.',
  },
  {
    id: 'docs',
    name: 'Docs',
    anchor: 500,
    brand: '#6B8E62',
    gradient: ['#6B8E62', '#8FBC8F'],
    semantic: { success: '#2E7D32', warning: '#F59E0B', error: '#E53935', info: '#0284C7' },
    /*
     * The light page canvas — the approved Docs v2 design. Cards stay white and sit on a pale
     * green-grey page, which is what separates a panel from the page without a heavier border. Every
     * other theme keeps a white page; `canvas` is optional for that reason.
     */
    canvas: '#F3F5F2',
    /* Docs ships its own faces — `themes/docs/typography.css`. */
    typography: true,
    description: 'Olive-green brand for the document and knowledge platform.',
  },
];

const INK = NEUTRAL[900],
  WHITE = '#FFFFFF';

for (const t of THEMES) {
  const p = ramp(t.brand, t.anchor);
  /*
   * The light page. White unless the theme names a canvas — and when it does, cards, popovers and
   * inputs stay white on top of it, so every text colour below has to clear *both* grounds. A
   * `-strong` chosen against white alone would pass the card and fail the page beside it.
   */
  const canvas = t.canvas ?? WHITE;
  const lightPages = canvas === WHITE ? [WHITE] : [WHITE, canvas];
  // Light scheme uses the brand as-is; dark lifts to a lighter step so it reads on a dark ground.
  const primaryDark = p[t.anchor <= 400 ? 300 : 400];
  const [fgRatio] = bestFg(t.brand, [WHITE, INK]);
  /*
   * `--primary` is a *fill*: it is paired with `--primary-foreground` and always sits behind
   * something. Used as text on a page background it is a different question, and for a light,
   * high-chroma brand the answer is different too — #00CFC1 on white is 1.96:1. `--primary-strong`
   * is the darkest-but-nearest step on the same ramp that clears WCAG AA for body text, so
   * `text-primary-strong` is safe everywhere `text-primary` was not.
   */
  const STEPS_DARKWARD = [400, 500, 600, 700, 800, 900, 950];
  const STEPS_LIGHTWARD = [400, 300, 200, 100, 50];
  const firstPassing = (order, bg, ratio = 4.5) =>
    order.map((s) => p[s]).find((c) => contrast(c, bg) >= ratio) ?? bestFg(bg, [WHITE, INK])[1];

  /*
   * The surface `--primary-strong` is actually used on is a brand *tint*, not the page — Phase 8.3.
   *
   * Choosing the first step that clears 4.5:1 against white looked right and was measurably wrong.
   * Nothing pairs this token with the bare page: `Badge` is `bg-primary/15 text-primary-strong`,
   * `Avatar` and `Tag` are `bg-primary/10`. A tint of the brand over white is *darker* than white,
   * so a value chosen to only just clear white necessarily falls short on the surface it ships on.
   * Docs measured 4.31:1 on a badge and 4.16:1 on an avatar in the running product while its token
   * measured a comfortable 5.07:1 against white, and School fails the avatar case at 4.31:1 too.
   * Two brands of four, from a rule that never looked at the real background.
   *
   * The candidate is therefore held against the worst surface the design system actually pairs it
   * with: a 15% tint over the page and a 10% tint over `--muted`/neutral-100. Alpha compositing is
   * done in sRGB, matching what the browser paints and what Phase 8.3 measured through a canvas.
   */
  const composite = (fg, bg, alpha) =>
    '#' +
    [0, 2, 4]
      .map((i) => {
        const f = parseInt(fg.slice(1 + i, 3 + i), 16);
        const b = parseInt(bg.slice(1 + i, 3 + i), 16);
        return Math.round(f * alpha + b * (1 - alpha))
          .toString(16)
          .padStart(2, '0');
      })
      .join('');

  /**
   * Every surface `text-primary-strong` is paired with, worst case first.
   *
   * `fill` is the `--primary` of that scheme, not the raw brand: the dark palette ships a lifted
   * step as `--primary`, so tinting with the brand would describe a surface the dark theme never
   * paints.
   */
  const tintedSurfaces = (fill, page, tintBase, brandTint = fill) => [
    composite(fill, page, 0.15),
    composite(fill, tintBase, 0.1),
    /*
     * A tint over another tint — Phase 8.6.
     *
     * `DataGrid` marks a selected row with `bg-primary/5` and a status `Badge` inside that row
     * paints `bg-<tone>/15` on top of it, so the label's real background is two translucent layers
     * deep. The rule modelled one. Measured, the difference is small and decisive: the badge that
     * clears 4.50:1 on the page composites to #d9e7da inside a selected row and measures 4.48:1.
     *
     * The selection wash is the brand's, not the tone's, which is why it is passed in separately:
     * a success badge inside a selected row sits on success-over-primary-over-page.
     */
    composite(fill, composite(brandTint, page, 0.05), 0.15),
  ];

  const clearsAll = (candidate, surfaces) =>
    surfaces.every((surface) => contrast(candidate, surface) >= 4.5);

  const lightSurfaces = lightPages.flatMap((page) => [
    page,
    ...tintedSurfaces(t.brand, page, NEUTRAL[100], t.brand),
  ]);
  const primaryStrong = clearsAll(t.brand, lightSurfaces)
    ? t.brand
    : (STEPS_DARKWARD.map((s) => p[s]).find((c) => clearsAll(c, lightSurfaces)) ??
      firstPassing(STEPS_DARKWARD, WHITE));

  // The dark scheme has the same pairing over the dark card, where a tint lightens rather than
  // darkens; the candidate still has to clear every surface it lands on rather than only the page.
  // NEUTRAL[800] because that is what this file writes as the dark `--muted`, a few lines below.
  // Guessing 900 here put the rule a step away from the token it is reasoning about, and the
  // palette test — which reads the emitted values rather than the assumption — caught it.
  const darkSurfaces = [
    NEUTRAL[950],
    ...tintedSurfaces(primaryDark, NEUTRAL[950], NEUTRAL[800], primaryDark),
  ];
  const primaryStrongDark =
    STEPS_LIGHTWARD.map((s) => p[s]).find((c) => clearsAll(c, darkSurfaces)) ??
    firstPassing(STEPS_LIGHTWARD, NEUTRAL[950]);

  /*
   * The focus ring is brand-derived, not a fixed accent.
   *
   * It used to be a hardcoded hex per theme, and three of the four had drifted off-brand — Group
   * and School shared one indigo, Work a fuchsia, none of which appears anywhere else in their
   * palettes. A focus ring is the most safety-critical colour in the system: it is the only thing
   * telling a keyboard user where they are, so it has to be both unmistakably visible *and*
   * recognisably the product's.
   *
   * The floor is 3:1 against the surface behind it — WCAG 2.2 SC 1.4.11, the non-text threshold —
   * rather than the 4.5:1 used for text, because a ring is a graphical boundary and holding it to
   * the text ratio would force every brand to a near-black ring and lose the brand entirely.
   */
  const ringClears = (c) => lightPages.every((page) => contrast(c, page) >= 3);
  const ring = ringClears(t.brand)
    ? t.brand
    : (STEPS_DARKWARD.map((s) => p[s]).find(ringClears) ?? firstPassing(STEPS_DARKWARD, WHITE, 3));
  const ringDark = firstPassing(STEPS_LIGHTWARD, NEUTRAL[950], 3);

  /*
   * Decorative accent pair. "Warm" and "cool" are absolute temperatures, not offsets from the
   * brand — rotating a blue brand's hue by -60 degrees lands in cyan, which is not warm. Each
   * accent is therefore pinned inside its own hue arc (amber for warm, azure for cool) and only
   * nudged by the brand hue, so the four themes differ without either name becoming a lie.
   *
   * They must not be aliased to --warning / --info either: a status colour carries meaning, an
   * accent is ornament, and one value for two roles makes them indistinguishable on screen.
   */
  const RAD = Math.PI / 180;
  const brandDeg = (((toLch(t.brand).h / RAD) % 360) + 360) % 360;
  const nudge = (brandDeg / 360) * 30 - 15; // deterministic per brand, within +/-15 degrees
  const at = (deg, L, C) => fromLch({ L, C, h: (deg + nudge) * RAD });
  const accentWarm = at(65, 0.72, 0.15);
  const accentCool = at(220, 0.7, 0.13);
  const accentWarmDark = at(65, 0.84, 0.12);
  const accentCoolDark = at(220, 0.82, 0.11);

  /*
   * Status colours have the same fill-vs-text split as the brand. The board values are chosen to
   * be read *against* — #22C55E is 2.28:1 on white — so a badge that renders its label in the raw
   * status colour is unreadable. Each `-strong` is the same hue darkened until it clears AA, found
   * by measurement rather than by eye.
   */
  const strongFor = (fill, walk, pages, tintBase, brandTint) => {
    const surfaces = pages.flatMap((page) => [
      page,
      ...tintedSurfaces(fill, page, tintBase, brandTint),
    ]);
    return walk(fill, surfaces);
  };
  const darkenUntilAll = (hex, surfaces) => {
    const c = toLch(hex);
    for (let L = c.L; L > 0.15; L -= 0.005) {
      const candidate = fromLch({ L, C: c.C, h: c.h });
      if (clearsAll(candidate, surfaces)) return candidate;
    }
    return INK;
  };
  const lightenUntilAll = (hex, surfaces) => {
    const c = toLch(hex);
    for (let L = c.L; L < 0.98; L += 0.005) {
      const candidate = fromLch({ L, C: c.C, h: c.h });
      if (clearsAll(candidate, surfaces)) return candidate;
    }
    return WHITE;
  };
  /*
   * A fill's foreground has to clear the fill *and* anything the platform paints over it.
   *
   * `bestFg` returns the better of white and ink, which is not the same as a passing one — Phase
   * 8.5 found `#E53935` + white at 4.23:1 chosen exactly that way. `fillForeground` returns `null`
   * rather than a failing colour, so nothing silently ships below AA.
   *
   * The guarantee is deliberately about the **solid** fill. A component that paints something over
   * the fill — `Gantt` washes its bar with `bg-background/30` to show progress — changes the
   * background beneath its own label, and for a mid-toned status colour no single foreground clears
   * both the fill and the washed fill. Requiring one drove every status fill to near-black in a
   * first attempt at this rule (`--success` #2E7D32 → #004D00), which is a brand redesign rather
   * than an accessibility fix. That composition belongs to the component; the palette's job is to
   * make the solid pairing honest.
   */
  const fillForeground = (fill) =>
    [WHITE, INK].find((candidate) => contrast(candidate, fill) >= 4.5) ?? null;

  /** Darken a fill only as far as needed for white or ink to clear it. */
  const fillWithLegibleForeground = (fill) => {
    if (fillForeground(fill) !== null) return fill;
    const c = toLch(fill);
    for (let L = c.L; L > 0.1; L -= 0.005) {
      const candidate = fromLch({ L, C: c.C, h: c.h });
      if (fillForeground(candidate) !== null) return candidate;
    }
    return fill;
  };

  const statusFill = Object.fromEntries(
    Object.entries(t.semantic).map(([k, v]) => [k, fillWithLegibleForeground(v)]),
  );
  const statusFg = Object.fromEntries(
    Object.entries(statusFill).map(([k, v]) => [k, fillForeground(v) ?? INK]),
  );

  const destructiveFill = statusFill.error;
  const destructiveFg = statusFg.error;

  // `Gantt` uses `bg-primary` for its default bar and washes it too, so the brand fill's foreground
  // is held to the same standard rather than to the solid colour alone.
  const primaryFg = fillForeground(t.brand) ?? bestFg(t.brand, [WHITE, INK])[1];

  /*
   * Tints are taken from the fill the palette *ships*, not the brand's raw input — Phase 8.6.
   *
   * `statusFill` may darken a semantic colour so one of white or ink clears it, and `Badge` then
   * tints that shipped value rather than the original. Holding `-strong` against tints of the input
   * left `--info-strong` at 4.48:1 on a badge inside a selected row: both numbers were computed
   * correctly, from two different backgrounds. The palette test caught it where the browser matrix
   * could not, because no story yet renders an info badge in a selected row.
   */
  const strong = Object.fromEntries(
    Object.entries(statusFill).map(([k, v]) => [
      k,
      strongFor(v, darkenUntilAll, lightPages, NEUTRAL[100], t.brand),
    ]),
  );
  const strongDark = Object.fromEntries(
    Object.entries(statusFill).map(([k, v]) => [
      k,
      strongFor(v, lightenUntilAll, [NEUTRAL[950]], NEUTRAL[800], primaryDark),
    ]),
  );
  const [, primaryFgDark] = bestFg(primaryDark, [WHITE, INK]);

  const scale = Object.entries(p)
    .map(([k, v]) => `  --primary-${k}: ${v};`)
    .join('\n');
  // Ten-step categorical chart ramp: brand-led, then evenly-spaced distinct hues.
  const charts = [
    p[t.anchor],
    p[Math.max(200, t.anchor - 400)],
    t.semantic.info,
    t.semantic.warning,
    t.semantic.success,
    '#8B5CF6',
    '#EC4899',
    '#14B8A6',
    '#F97316',
    '#64748B',
  ];
  const chartVars = (arr) => arr.map((c, i) => `  --chart-${i + 1}: ${c};`).join('\n');

  const css = `/**
 * ${t.name} palette — the complete set of values for the theme contract.
 *
 * THE single physical colour file for the ${t.name} brand. Never imported on its own: the theme
 * entry point (\`themes/${t.id}/index.css\`) pairs it with the contract in \`themes/base/base.css\`
 * and the shared neutral ramp in \`themes/base/neutrals.css\`.
 *
 * Only branding lives here. Structure — spacing, radius, elevation, motion, the neutral ramp —
 * is shared by every theme and must never be forked into this file. Light = :root, dark = .dark.
 *
 * GENERATED from the brand hex ${t.brand} by scripts/generate-palettes.mjs. Re-run that script
 * rather than hand-editing a scale step, so the ramp stays perceptually even.
 */

:root {
  /* Brand tints consumed by the shared elevation geometry in base.css (R G B channels). */
  --shadow-tint: ${rgbChannels(p[900])};
  --glow-tint: ${rgbChannels(t.brand)};

  /* Primary scale */
${scale}

  /* Semantic roles — light */
  --background: ${canvas};
  --foreground: ${NEUTRAL[900]};
  --card: ${WHITE};
  --card-foreground: ${NEUTRAL[900]};
  --popover: ${WHITE};
  --popover-foreground: ${NEUTRAL[900]};
  --primary: ${t.brand};
  --primary-foreground: ${primaryFg};
  --primary-strong: ${primaryStrong};
  --secondary: ${NEUTRAL[100]};
  --secondary-foreground: ${NEUTRAL[800]};
  --muted: ${NEUTRAL[100]};
  --muted-foreground: ${NEUTRAL[500]};
  --accent: ${p[50]};
  --accent-foreground: ${p[800]};
  --destructive: ${destructiveFill};
  --destructive-foreground: ${destructiveFg};
  --border: ${NEUTRAL[200]};
  --input: ${NEUTRAL[200]};
  --ring: ${ring};
  --accent-warm: ${accentWarm};
  --accent-cool: ${accentCool};
  --success: ${statusFill.success};
  --success-foreground: ${statusFg.success};
  --destructive-strong: ${strong.error};
  --success-strong: ${strong.success};
  --warning: ${statusFill.warning};
  --warning-foreground: ${statusFg.warning};
  --warning-strong: ${strong.warning};
  --info: ${statusFill.info};
  --info-foreground: ${statusFg.info};
  --info-strong: ${strong.info};

  /* Data-visualisation ramp */
${chartVars(charts)}
}

.dark {
  --shadow-tint: 0 0 0;

  --background: ${NEUTRAL[950]};
  --foreground: ${NEUTRAL[50]};
  --card: ${NEUTRAL[900]};
  --card-foreground: ${NEUTRAL[50]};
  --popover: ${NEUTRAL[900]};
  --popover-foreground: ${NEUTRAL[50]};
  --primary: ${primaryDark};
  --primary-foreground: ${primaryFgDark};
  --primary-strong: ${primaryStrongDark};
  --secondary: ${NEUTRAL[800]};
  --secondary-foreground: ${NEUTRAL[50]};
  --muted: ${NEUTRAL[800]};
  --muted-foreground: ${NEUTRAL[400]};
  --accent: ${NEUTRAL[800]};
  --accent-foreground: ${NEUTRAL[50]};
  --destructive: ${destructiveFill};
  --border: rgb(255 255 255 / 0.12);
  --input: rgb(255 255 255 / 0.16);
  --ring: ${ringDark};
  --accent-warm: ${accentWarmDark};
  --accent-cool: ${accentCoolDark};
  --destructive-strong: ${strongDark.error};
  --success-strong: ${strongDark.success};
  --warning-strong: ${strongDark.warning};
  --info-strong: ${strongDark.info};
${t.liftOnDark ? `  --chart-1: ${primaryDark};\n  --chart-2: ${p[200]};\n` : ''}}
`;
  mkdirSync(`${OUT}/${t.id}`, { recursive: true });
  writeFileSync(`${OUT}/${t.id}/palette.css`, css);

  /*
   * The same palette as data, for consumers that cannot read CSS custom properties: a server that
   * renders its own pages (Identity's sign-in), HTML email, PDF output and the Flutter apps. It is
   * parsed out of the CSS just written rather than assembled again, so the two can never disagree.
   */
  const block = (selector) => {
    const body = css.slice(css.indexOf(`${selector} {`)).split('\n}')[0];
    return Object.fromEntries(
      [...body.matchAll(/^\s+--([a-z0-9-]+):\s*([^;]+);/gm)].map(([, k, v]) => [k, v.trim()]),
    );
  };
  const light = block(':root');
  const dark = block('.dark');
  const scaleOut = Object.fromEntries(
    Object.entries(light)
      .filter(([k]) => /^primary-\d+$/.test(k))
      .map(([k, v]) => [k.slice('primary-'.length), v]),
  );
  const semantic = (vars) =>
    Object.fromEntries(Object.entries(vars).filter(([k]) => !/^primary-\d+$/.test(k)));
  writeFileSync(
    `${OUT}/${t.id}/palette.json`,
    `${JSON.stringify(
      {
        $comment: `GENERATED from the brand hex ${t.brand} by scripts/generate-palettes.mjs, alongside palette.css. Do not edit.`,
        id: t.id,
        name: t.name,
        brand: t.brand,
        scale: scaleOut,
        light: semantic(light),
        dark: { ...semantic(light), ...semantic(dark) },
      },
      null,
      2,
    )}\n`,
  );

  const brandTs = `/**
 * ${t.name} brand swatches — the fixed hexes that the CSS palette cannot express.
 *
 * The runtime palette (\`palette.css\`) is the single source of truth for every *semantic*
 * colour. This module carries only what a semantic palette has no slot for: the raw brand
 * hexes and gradient stops, for surfaces that cannot read CSS custom properties at all —
 * HTML email, OG images, favicons, PDF output.
 */
export const brand = {
  /** Primary brand hue, light and deep variants. */
  color: {
    DEFAULT: '${t.brand}',
    light: '${p[t.anchor <= 400 ? 200 : 400]}',
    dark: '${p[950]}',
  },
  /** Gradient stops used by brand surfaces (light → primary → deep). */
  gradientStops: {
    from: '${t.gradient[1]}',
    via: '${t.brand}',
    to: '${p[950]}',
  },
  /** Static neutral scale, for surfaces that cannot read CSS variables (email, OG images). */
  neutral: {
    0: '${WHITE}',
    bg: '${NEUTRAL[50]}',
    surface: '${NEUTRAL[100]}',
    border: '${NEUTRAL[200]}',
    input: '${NEUTRAL[200]}',
    mutedText: '${NEUTRAL[500]}',
    ink: '${NEUTRAL[900]}',
  },
} as const;
`;
  writeFileSync(`${OUT}/${t.id}/brand.ts`, brandTs);

  writeFileSync(
    `${OUT}/${t.id}/index.css`,
    `/**
 * ${t.name} theme entry point.
 *
 *   @import 'tailwindcss';
 *   @import '@munaxa/platform/css/themes/${t.id}';
 */
@import '../base/base.css';
@import './palette.css';
${t.typography ? "@import './typography.css';\n" : ''}`,
  );

  console.log(
    `${t.id.padEnd(7)} fill=${t.brand} on=${primaryFg} (${fgRatio.toFixed(2)}:1)  ` +
      `text=${primaryStrong} (${contrast(primaryStrong, WHITE).toFixed(2)}:1)  ` +
      `dark text=${primaryStrongDark} (${contrast(primaryStrongDark, NEUTRAL[950]).toFixed(2)}:1)`,
  );
}

const neutrals = `/**
 * The shared neutral ramp.
 *
 * Greyscale is *structure*, not branding: every product renders the same surfaces, borders and
 * text greys, and only the brand hue changes between themes. Keeping the ramp here — rather than
 * copying it into each palette — is what makes "a theme overrides only branding" true.
 *
 * Imported by \`base.css\`; never imported directly by an application.
 */
:root {
${Object.entries(NEUTRAL)
  .map(([k, v]) => `  --neutral-${k}: ${v};`)
  .join('\n')}
}
`;
writeFileSync(`${OUT}/base/neutrals.css`, neutrals);
console.log('wrote base/neutrals.css');
