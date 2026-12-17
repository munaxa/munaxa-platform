import { clock, call, show } from './api.mjs';
import { S, save, must, items } from './lib.mjs';
await clock('2026-10-25T08:10:00Z');
const sal = await must('hr-admin', 'POST', '/compensation/recurring', {
  employmentId: S.employmentId,
  componentId: S.basicComponentId,
  amount: { amountMinor: '1000000', currencyCode: 'JOD', currencyExponent: 3 },
  effectiveFrom: '2026-11-01',
});
console.log('salary', JSON.stringify(sal));
S.salary = sal;
const pending = await call('payroll-approver', 'GET', '/compensation/approvals');
console.log('approver queue', pending.status, JSON.stringify(pending.body).slice(0, 600));
save();
