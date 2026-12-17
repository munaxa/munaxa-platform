import { clock, call, show } from './api.mjs';
import { S, must, items } from './lib.mjs';
await clock('2026-10-25T07:40:00Z');
const pid = S.leave.annual.leavePolicyId;
const pols = items((await call('hr-admin', 'GET', '/leave/policies')).body);
const v = pols.find((p) => p.leavePolicyId === pid).version;
console.log('version', v);
let r = await call('hr-admin', 'PATCH', `/leave/policies/${pid}/yearly-days`, {
  expectedVersion: v,
  bands: [
    { fromYears: 0, minutes: 14 * 480 },
    { fromYears: 5, minutes: 21 * 480 },
  ],
  carryOverMethod: 'none',
});
console.log('yearly-days', r.status, JSON.stringify(r.body).slice(0, 300));
r = await call('hr-admin', 'POST', '/leave/balances/recalculation', {});
r = await call('hr-admin', 'POST', '/leave/accrual-runs', {
  leavePolicyId: pid,
  periodStart: '2026-01-01',
  periodEnd: '2026-12-31',
  limit: 1000,
});
console.log('accrual', r.status, JSON.stringify(r.body).slice(0, 500));
r = await call('hr-admin', 'POST', '/leave/balances/recalculation', {});
for (const e of [S.employmentId, S.manager.employmentId]) {
  r = await call('hr-admin', 'GET', `/leave/balances?employmentId=${e}`);
  show(r.body);
}
