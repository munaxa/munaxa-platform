import { clock, call } from './api.mjs';
import { S, save, items } from './lib.mjs';
import { writeFileSync } from 'node:fs';
await clock('2026-12-01T09:00:00Z');
let r = await call('hr-admin', 'POST', `/payroll/runs/${S.runId}/approval`, {});
console.log(
  'HR (who calculated) tries to approve own run:',
  r.status,
  JSON.stringify(r.body.detail ?? r.body),
);
r = await call('payroll-approver', 'POST', `/payroll/runs/${S.runId}/approval`, {
  comment: 'Checked November',
});
console.log('approver approves:', r.status, JSON.stringify(r.body).slice(0, 300));
if (r.status >= 300 && /digest/i.test(JSON.stringify(r.body))) {
  const run = (await call('payroll-approver', 'GET', `/payroll/runs/${S.runId}`)).body;
  console.log(JSON.stringify(run).slice(0, 600));
}
await clock('2026-12-01T09:30:00Z');
r = await call('payroll-approver', 'POST', `/payroll/runs/${S.runId}/finalization`);
console.log('finalize:', r.status, JSON.stringify(r.body).slice(0, 300));
const pi = await call(
  'payroll-approver',
  'GET',
  `/payroll/runs/${S.runId}/payment-instructions?size=200`,
);
console.log('payment instructions', pi.status, JSON.stringify(pi.body, null, 1).slice(0, 2500));
writeFileSync('payment-instructions.json', JSON.stringify(pi.body, null, 1));
const ms = await call('employee', 'GET', '/me/payroll/payslips');
console.log('employee sees payslips:', ms.status, JSON.stringify(ms.body).slice(0, 400));
const acc = await call(
  'payroll-approver',
  'GET',
  `/payroll/runs/${S.runId}/accounting-output?size=200`,
);
writeFileSync('accounting.json', JSON.stringify(acc.body, null, 1));
console.log('accounting', acc.status);
