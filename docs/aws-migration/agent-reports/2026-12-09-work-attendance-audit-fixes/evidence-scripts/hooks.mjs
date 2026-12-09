import { pathToFileURL } from 'node:url';
import { existsSync } from 'node:fs';
const WS = '/tmp/audit/ws/packages';
const map = {
  '@work/kernel': `${WS}/kernel/src/index.ts`,
  '@work/testing': `${WS}/testing/src/index.ts`,
  '@work/persistence': `${WS}/persistence/src/index.ts`,
  'pg': '/tmp/audit/scripts/stub-pg.mjs',
  'vitest': '/tmp/audit/scripts/vitest-shim.mjs',
};
export async function resolve(spec, ctx, next) {
  if (map[spec]) return { url: pathToFileURL(map[spec]).href, shortCircuit: true };
  if (spec.startsWith('@work/') ) {
    const [, pkg, ...rest] = spec.split('/');
    const base = existsSync(`${WS}/modules/${pkg}`) ? `${WS}/modules/${pkg}` : `${WS}/${pkg}`;
    const sub = rest.length ? `/src/${rest.join('/')}.ts` : '/src/index.ts';
    return { url: pathToFileURL(base + sub).href, shortCircuit: true };
  }
  if ((spec.startsWith('.') ) && spec.endsWith('.js') && ctx.parentURL?.includes('/tmp/audit/')) {
    const u = new URL(spec.replace(/\.js$/, '.ts'), ctx.parentURL);
    if (existsSync(u)) return { url: u.href, shortCircuit: true };
  }
  return next(spec, ctx);
}
