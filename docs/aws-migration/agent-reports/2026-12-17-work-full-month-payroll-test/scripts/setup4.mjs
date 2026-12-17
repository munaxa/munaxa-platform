import { clock, call } from './api.mjs';
import { S, save, must, items } from './lib.mjs';
await clock('2026-10-25T08:00:00Z');
const hr = (m, p, b) => must('hr-admin', m, p, b);
const ap = (m, p, b) => must('payroll-approver', m, p, b);
// Legal entity on the head office
let r = await call('hr-admin', 'POST', `/organization/units/${S.unitId}/legal-entity`, {
  countryCode: 'JO',
  registeredName: { en: 'Munaxa Test Company', ar: 'شركة Munaxa التجريبية' },
  registrationNumber: 'TEST-0001',
  currencyCode: 'JOD',
  effectiveFrom: '2026-01-01',
});
console.log('legal entity', r.status, JSON.stringify(r.body).slice(0, 300));
if (r.status >= 300) {
  const ut = await hr('POST', '/organization/unit-types', {
    code: 'legal-company',
    name: { en: 'Legal company', ar: 'شركة قانونية' },
    ordinal: 1,
    allowedAtRoot: true,
    carriesLegalEntity: true,
  });
  const u = await hr('POST', '/organization/units', {
    unitTypeId: ut.unitTypeId,
    code: 'test-co',
    name: { en: 'Munaxa Test Company', ar: 'شركة Munaxa التجريبية' },
    effectiveFrom: '2026-01-01',
  });
  S.legalUnitId = u.unitId;
  r = await call('hr-admin', 'POST', `/organization/units/${u.unitId}/legal-entity`, {
    countryCode: 'JO',
    registeredName: { en: 'Munaxa Test Company', ar: 'شركة Munaxa التجريبية' },
    registrationNumber: 'TEST-0001',
    currencyCode: 'JOD',
    effectiveFrom: '2026-01-01',
  });
  console.log('legal entity (2nd try)', r.status, JSON.stringify(r.body).slice(0, 300));
}
S.legalEntityId = r.body.legalEntityId;
// Pay setup: plan + basic component (the "Set up pay" button)
const plan = await hr('POST', '/compensation/plans', {
  code: 'standard',
  name: { en: 'Standard pay', ar: 'الأجر القياسي' },
  defaultCurrencyCode: 'JOD',
  defaultCurrencyExponent: 3,
  approvalRequired: true,
  approvalsRequired: 1,
});
await hr('POST', `/compensation/plans/${plan.compensationPlanId}/publication`, {
  expectedVersion: 1,
});
await hr('POST', `/compensation/plans/${plan.compensationPlanId}/assignments`, {
  scope: 'tenant',
  effectiveFrom: '2020-01-01',
});
const comp = await hr('POST', '/compensation/components', {
  code: 'basic',
  name: { en: 'Basic salary', ar: 'الراتب الأساسي' },
  kind: 'base',
  calculationBasis: 'fixed_amount',
  roundingMode: 'half-up',
  payrollTreatmentCode: 'ordinary',
});
await hr('POST', `/compensation/components/${comp.componentId}/publication`, {
  expectedVersion: 1,
});
S.basicComponentId = comp.componentId;
// Payroll group (the "Payroll group" form)
const g = await hr('POST', '/payroll/groups', {
  legalEntityId: S.legalEntityId,
  code: 'monthly-staff',
  name: { en: 'Monthly staff', ar: 'الموظفون الشهريون' },
  payFrequency: 'monthly',
  permittedCurrencies: [{ code: 'JOD', exponent: 3 }],
  prorationBasis: 'calendar_days',
  roundingMode: 'half-up',
  paysSuspended: false,
  expenseAccount: 'payroll-expense',
  deductionAccount: 'payroll-deductions',
  payableAccount: 'payroll-payable',
  paymentMethodCode: 'bank-transfer',
});
S.payrollGroupId = g.payrollGroupId;
console.log('group', JSON.stringify(g));
// Hire step 3: salary 1,000 JOD from 1 Nov
const sal = await call('hr-admin', 'POST', '/compensation/recurring', {
  employmentId: S.employmentId,
  componentId: S.basicComponentId,
  amount: { amountMinor: 1000000, currencyCode: 'JOD', currencyExponent: 3 },
  effectiveFrom: '2026-11-01',
});
console.log('salary', sal.status, JSON.stringify(sal.body));
S.salary = sal.body;
save();
