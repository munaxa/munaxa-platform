import { call } from './api.mjs';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
export const S = existsSync('/tmp/scn/state.json')
  ? JSON.parse(readFileSync('/tmp/scn/state.json'))
  : {};
export const save = () => writeFileSync('/tmp/scn/state.json', JSON.stringify(S, null, 1));
export const must = async (who, m, p, b, ok = [200, 201, 204]) => {
  const r = await call(who, m, p, b);
  if (!ok.includes(r.status)) {
    console.log('FAILED', who, m, p, r.status, JSON.stringify(r.body));
    throw new Error('step failed');
  }
  return r.body;
};
export const items = (b) => (Array.isArray(b) ? b : (b.items ?? b.data ?? b.results ?? []));
