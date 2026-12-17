import { clock, call } from './api.mjs';
import { S, save, items, must } from './lib.mjs';
import { writeFileSync } from 'node:fs';
const out = {};
await clock('2026-12-01T07:00:00Z');
const per = await must('hr-admin', 'POST', '/payroll/periods', {
  payrollGroupId: S.payrollGroupId,
  code: '2026-11',
  periodStart: '2026-11-01',
  periodEnd: '2026-11-30',
  paymentDate: '2026-11-30',
});
await must('hr-admin', 'POST', `/payroll/periods/${per.payrollPeriodId}/status`, {
  status: 'open',
  expectedVersion: per.version ?? 1,
});
S.periodId = per.payrollPeriodId;
let runId;
let calc;
for (let i = 0; i < 10; i++) {
  calc = await call('hr-admin', 'POST', '/payroll/runs/calculation', {
    payrollPeriodId: S.periodId,
    ...(runId ? { payrollRunId: runId } : {}),
    maxBatches: 5,
  });
  console.log('calc', calc.status, JSON.stringify(calc.body).slice(0, 300));
  if (calc.status >= 300) break;
  runId = calc.body.payrollRunId;
  if (calc.body.complete) break;
}
S.runId = runId;
save();
out.run = (await call('hr-admin', 'GET', `/payroll/runs/${runId}`)).body;
out.results = (await call('hr-admin', 'GET', `/payroll/runs/${runId}/results?size=100`)).body;
for (const r of items(out.results)) {
  out[`earnings-${r.employmentId}`] = (
    await call('hr-admin', 'GET', `/payroll/results/${r.payrollResultId}/earnings`)
  ).body;
  out[`deductions-${r.employmentId}`] = (
    await call('hr-admin', 'GET', `/payroll/results/${r.payrollResultId}/deductions`)
  ).body;
  out[`payslip-${r.employmentId}`] = (
    await call('hr-admin', 'GET', `/payroll/results/${r.payrollResultId}/payslip`)
  ).body;
}
writeFileSync('payroll-calculated.json', JSON.stringify(out, null, 1));
console.log('run', JSON.stringify(out.run).slice(0, 700));
for (const r of items(out.results)) console.log('result', JSON.stringify(r).slice(0, 700));
