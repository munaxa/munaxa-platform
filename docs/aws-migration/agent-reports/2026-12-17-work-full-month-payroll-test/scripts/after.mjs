import { clock, call, show } from './api.mjs';
import { S, save, items } from './lib.mjs';
import { writeFileSync } from 'node:fs';
await clock('2026-12-01T06:00:00Z');
let total = { recalculated: 0 };
for (let i = 0; i < 10; i++) {
  const r = await call('hr-admin', 'POST', '/attendance/recalculation', {});
  console.log('recalc', r.status, JSON.stringify(r.body).slice(0, 200));
  if (r.status >= 300 || r.body.recalculated + r.body.unchanged === 0 || r.body.examined < 200)
    break;
}
const days = await call(
  'hr-admin',
  'GET',
  `/attendance/days?employmentId=${S.employmentId}&from=2026-11-01&to=2026-11-30&size=100`,
);
writeFileSync('days.json', JSON.stringify(days.body, null, 1));
console.log('days', days.status, items(days.body).length);
const ds = items(days.body);
if (ds[0]) console.log(Object.keys(ds[0]).join(','));
for (const d of ds.sort((a, b) =>
  (a.workDate ?? a.onDate ?? '').localeCompare(b.workDate ?? b.onDate ?? ''),
))
  console.log(JSON.stringify(d).slice(0, 400));
const bal = await call('hr-admin', 'GET', `/leave/balances?employmentId=${S.employmentId}`);
writeFileSync('balances.json', JSON.stringify(bal.body, null, 1));
for (const b of items(bal.body))
  console.log(
    'balance',
    b.leaveTypeId,
    'accrued',
    b.accruedMinutes,
    'consumed',
    b.consumedMinutes,
    'available',
    b.availableMinutes,
    'notYet',
    b.notYetEarnedMinutes,
  );
