import { isDeepStrictEqual, inspect } from 'node:util';
const root = {
  name: '',
  tests: [],
  children: [],
  before: [],
  beforeAll: [],
  afterAll: [],
  skip: false,
  parent: null,
};
let cur = root;
const OC = Symbol('oc');
export const describe = (name, fn) => {
  const s = {
    name,
    tests: [],
    children: [],
    before: [],
    beforeAll: [],
    afterAll: [],
    skip: false,
    parent: cur,
  };
  cur.children.push(s);
  const p = cur;
  cur = s;
  fn();
  cur = p;
};
describe.skip = (name, fn) => {
  describe(name, fn);
  cur.children.at(-1).skip = true;
};
export const it = (name, fn) => cur.tests.push({ name, fn });
it.skip = (name) => cur.tests.push({ name, skip: true });
export const test = it;
export const beforeEach = (fn) => cur.before.push(fn);
export const afterEach = () => {};
export const beforeAll = (fn) => cur.beforeAll.push(fn);
export const afterAll = (fn) => cur.afterAll.push(fn);
const clean = (v) => {
  if (v === null || typeof v !== 'object' || v instanceof Date) return v;
  if (Array.isArray(v)) return v.map(clean);
  const o = {};
  for (const [k, x] of Object.entries(v)) if (x !== undefined) o[k] = clean(x);
  return o;
};
const match = (a, e) => {
  if (e && e[OC]) return a && typeof a === 'object' && match(a, e.v);
  if (e === null || typeof e !== 'object' || e instanceof Date)
    return isDeepStrictEqual(clean(a), clean(e));
  if (Array.isArray(e))
    return Array.isArray(a) && a.length === e.length && e.every((x, i) => match(a[i], x));
  return a !== null && typeof a === 'object' && Object.keys(e).every((k) => match(a[k], e[k]));
};
const eq = (a, e) => {
  if (e && e[OC]) return match(a, e.v);
  return (
    isDeepStrictEqual(clean(a), clean(e)) ||
    (typeof e === 'object' &&
      e !== null &&
      !Array.isArray(e) &&
      !(e instanceof Date) &&
      a &&
      typeof a === 'object' &&
      Object.keys(clean(e)).length === Object.keys(clean(a)).length &&
      Object.keys(clean(e)).every((k) => eq(a[k], e[k]))) ||
    (Array.isArray(e) &&
      Array.isArray(a) &&
      a.length === e.length &&
      e.every((x, i) => eq(a[i], x)))
  );
};
const mk = (a, neg) => {
  const c = (ok, msg) => {
    if (ok === neg) throw new Error((neg ? 'NOT ' : '') + msg);
  };
  return {
    toBe: (e) => c(Object.is(a, e), `expected ${inspect(a)} toBe ${inspect(e)}`),
    toEqual: (e) =>
      c(eq(a, e), `expected ${inspect(a, { depth: 4 })} toEqual ${inspect(e, { depth: 4 })}`),
    toMatchObject: (e) =>
      c(
        match(a, e),
        `expected ${inspect(a, { depth: 4 })} toMatchObject ${inspect(e, { depth: 4 })}`,
      ),
    toHaveLength: (n) => c(a?.length === n, `expected length ${a?.length} to be ${n}`),
    toContain: (e) =>
      c(
        typeof a === 'string' ? a.includes(e) : [...a].some((x) => Object.is(x, e)),
        `expected ${inspect(a)} toContain ${inspect(e)}`,
      ),
    toBeUndefined: () => c(a === undefined, `expected ${inspect(a)} undefined`),
    toBeDefined: () => c(a !== undefined, `expected defined`),
    toBeCloseTo: (e, d = 2) => c(Math.abs(a - e) < 10 ** -d / 2, `expected ${a} close to ${e}`),
    toBeGreaterThan: (e) => c(a > e, `expected ${a} > ${e}`),
  };
};
export const expect = (a) => {
  const m = mk(a, false);
  m.not = mk(a, true);
  return m;
};
expect.objectContaining = (v) => ({ [OC]: true, v });
export const vi = { fn: () => () => {} };
const chain = (s) => (s ? [...chain(s.parent), s] : []);
export const run = async (label) => {
  let pass = 0,
    fail = 0,
    skip = 0;
  const fails = [];
  const walk = async (s, skipped) => {
    const sk = skipped || s.skip;
    if (!sk) for (const f of s.beforeAll) await f();
    for (const t of s.tests) {
      const name = [
        ...chain(s)
          .map((x) => x.name)
          .filter(Boolean),
        t.name,
      ].join(' > ');
      if (sk || t.skip) {
        skip++;
        continue;
      }
      try {
        for (const x of chain(s)) for (const f of x.before) await f();
        await t.fn();
        pass++;
      } catch (e) {
        fail++;
        fails.push(name + ' :: ' + (e?.message ?? e).toString().slice(0, 400));
      }
    }
    for (const ch of s.children) await walk(ch, sk);
    if (!sk) for (const f of s.afterAll) await f();
  };
  await walk(root, false);
  console.log(`${label}: ${pass} passed, ${fail} failed, ${skip} skipped`);
  for (const f of fails) console.log('  FAIL ' + f);
  root.tests = [];
  root.children = [];
  root.before = [];
  return { pass, fail, skip };
};
