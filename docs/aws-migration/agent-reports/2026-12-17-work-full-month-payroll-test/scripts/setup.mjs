import { clock } from './api.mjs';
import { S, save, must, items } from './lib.mjs';
import pg from '/home/claude/munaxa-work/apps/api/node_modules/pg/lib/index.js';
await clock('2026-10-25T06:00:00Z');
const hr = (m, p, b) => must('hr-admin', m, p, b);
S.unitTypeId = (
  await hr('POST', '/organization/unit-types', {
    code: 'company',
    name: { en: 'Company', ar: 'شركة' },
    ordinal: 0,
    allowedAtRoot: true,
  })
).unitTypeId;
S.unitId = (
  await hr('POST', '/organization/units', {
    unitTypeId: S.unitTypeId,
    code: 'hq',
    name: { en: 'Head office', ar: 'المكتب الرئيسي' },
    effectiveFrom: '2026-01-01',
  })
).unitId;
S.positionId = (
  await hr('POST', '/organization/positions', {
    code: 'ACCT',
    title: { en: 'Accountant', ar: 'محاسب' },
    effectiveFrom: '2026-01-01',
  })
).positionId;
S.mgrPositionId = (
  await hr('POST', '/organization/positions', {
    code: 'FIN-MGR',
    title: { en: 'Finance manager', ar: 'مدير مالي' },
    effectiveFrom: '2026-01-01',
  })
).positionId;
async function hire(num, en, ar, nid, start, positionId, managerEmploymentId) {
  const personId = (
    await hr('POST', '/people', {
      personNumber: num,
      legalName: { en, ar },
      dateOfBirth: '1995-04-12',
      effectiveFrom: start,
    })
  ).personId;
  await hr('POST', `/people/${personId}/identifiers`, {
    identifierType: 'national-id',
    value: nid,
  });
  await hr('POST', `/people/${personId}/nationalities`, { countryCode: 'JO', isPrimary: true });
  const job = await hr('POST', '/employments', {
    personId,
    employmentTypeCode: 'full-time',
    startDate: start,
  });
  const e = job.employmentId;
  await hr('POST', `/employments/${e}/assignments`, {
    unitId: S.unitId,
    positionId,
    effectiveFrom: start,
  });
  await hr('POST', `/employments/${e}/contracts`, {
    contractTypeCode: 'indefinite',
    startDate: start,
    workingHoursPerWeek: 40,
  });
  if (managerEmploymentId)
    await hr('POST', `/employments/${e}/manager`, { managerEmploymentId, effectiveFrom: start });
  const v = (await hr('GET', `/employments/${e}`)).employment.version;
  await hr('POST', `/employments/${e}/status`, { status: 'active', expectedVersion: v });
  const pv = (await hr('GET', `/people/${personId}`)).version;
  await hr('PATCH', `/people/${personId}/status`, { status: 'active', expectedVersion: pv });
  return { personId, employmentId: e, number: job.employmentNumber };
}
const mgr = await hire(
  'P-1000',
  'Layla Test Manager',
  'ليلى المديرة',
  '9851012345',
  '2025-01-01',
  S.mgrPositionId,
);
S.manager = mgr;
const emp = await hire(
  'P-1001',
  'Omar Test Haddad',
  'عمر حداد',
  '9951012345',
  '2026-11-01',
  S.positionId,
  mgr.employmentId,
);
S.employee = emp;
S.employmentId = emp.employmentId;
S.personId = emp.personId;
// Link the two sign-ins to their jobs (what giving a login does)
const db = new pg.Client({ connectionString: 'postgresql://work:work@127.0.0.1:5432/work' });
await db.connect();
const ms = (
  await db.query(
    `select m.id, u.platform_user_id sub from tenant_membership m join workforce_user u on u.id=m.workforce_user_id`,
  )
).rows;
await db.end();
const mid = (sub) => ms.find((x) => x.sub === sub).id;
await hr('POST', `/identity/members/${mid('employee')}/employments`, {
  employmentId: emp.employmentId,
  isPrimary: true,
});
await hr('POST', `/identity/members/${mid('line-manager')}/employments`, {
  employmentId: mgr.employmentId,
  isPrimary: true,
});
save();
console.log(JSON.stringify(S, null, 1));
