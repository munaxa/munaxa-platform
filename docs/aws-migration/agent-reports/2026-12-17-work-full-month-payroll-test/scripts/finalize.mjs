import { clock, call } from './api.mjs';
import { S, items } from './lib.mjs';
import { writeFileSync } from 'node:fs';
await clock('2026-12-01T10:00:00Z');
let r = await call('payroll-approver', 'POST', `/payroll/runs/${S.runId}/finalization`);
console.log('finalize (with local fix):', r.status, JSON.stringify(r.body).slice(0, 300));
const pi = await call(
  'payroll-approver',
  'GET',
  `/payroll/runs/${S.runId}/payment-instructions?size=200`,
);
console.log('payment instructions', pi.status, JSON.stringify(pi.body, null, 1));
writeFileSync('payment-instructions.json', JSON.stringify(pi.body, null, 1));
const acc = await call('hr-admin', 'GET', `/payroll/runs/${S.runId}/accounting-output?size=200`);
writeFileSync('accounting.json', JSON.stringify(acc.body, null, 1));
for (const l of items(acc.body))
  console.log(
    'journal',
    l.direction,
    l.accountReference,
    l.purpose,
    l.amount?.amount ?? l.amount?.amountMinor,
  );
const ms = await call('employee', 'GET', '/me/payroll/payslips');
console.log('employee sees payslips:', ms.status, JSON.stringify(ms.body).slice(0, 500));
writeFileSync('my-payslips.json', JSON.stringify(ms.body, null, 1));
