import { clock, call, show } from './api.mjs';
import { S, save, must } from './lib.mjs';
await clock('2026-10-26T07:00:00Z');
const d = await must('payroll-approver', 'POST', '/compensation/approvals/decision', {
  subjectKind: 'recurring',
  subjectId: S.salary.recurringId,
  decision: 'approved',
});
console.log('approved', JSON.stringify(d));
// Bank account (IBAN with a valid check digit) and statutory profile
const bban = 'CBJO' + '0010' + '000000123456789012';
const num = (bban + 'JO00').replace(/[A-Z]/g, (c) => String(c.charCodeAt(0) - 55));
const check = String(98 - Number(BigInt(num) % 97n)).padStart(2, '0');
const iban = `JO${check}${bban}`;
console.log('IBAN', iban, iban.length);
let r = await call('hr-admin', 'PUT', `/payroll/employments/${S.employmentId}/bank-account`, {
  iban,
  accountHolder: 'Omar Test Haddad',
  bankName: 'Test Bank',
});
console.log('bank', r.status, JSON.stringify(r.body).slice(0, 300));
r = await call('hr-admin', 'PUT', `/payroll/employments/${S.employmentId}/statutory-profiles/JO`, {
  profile: {
    residency: 'resident',
    nationality: 'jordanian',
    familyStatusCertificateFiled: false,
    claimsDependantsExemption: false,
    ssc: { category: 'private_sector' },
  },
});
console.log('statutory', r.status, JSON.stringify(r.body).slice(0, 300));
S.iban = iban;
save();
