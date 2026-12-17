import { clock } from './api.mjs';
import { S, save, must, items } from './lib.mjs';
const now = await clock('2026-10-25T07:00:00Z');
const today = now.slice(0, 10);
const hr = (m, p, b) => must('hr-admin', m, p, b);
// --- Attendance: shift 08:00-17:00 with unpaid 13:00-14:00 break, Sun-Thu rota, rules
S.shiftId = (
  await hr('POST', '/attendance/shifts', {
    code: 'office-day',
    name: { en: 'Office day 08:00-17:00', ar: 'دوام المكتب' },
    kind: 'fixed',
    startLocal: '08:00',
    endLocal: '17:00',
    graceInMinutes: 0,
    graceOutMinutes: 0,
  })
).shiftId;
const sp = `/attendance/shifts/${S.shiftId}`;
const segs = [
  { kind: 'work', startLocal: '08:00', endLocal: '13:00' },
  { kind: 'break', startLocal: '13:00', endLocal: '14:00', paid: false },
  { kind: 'work', startLocal: '14:00', endLocal: '17:00' },
];
for (const [i, seg] of segs.entries())
  await hr('POST', `${sp}/segments`, { sequence: i + 1, ...seg });
await hr('POST', `${sp}/publication`, {
  expectedVersion: items(await hr('GET', '/attendance/shifts')).find((s) => s.shiftId === S.shiftId)
    .version,
});
S.scheduleId = (
  await hr('POST', '/attendance/schedules', {
    code: 'sun-thu',
    name: { en: 'Sunday to Thursday', ar: 'الأحد إلى الخميس' },
    zone: 'Asia/Amman',
    cycleLengthDays: 7,
    cycleAnchorDate: '2026-11-01',
  })
).scheduleId;
const scp = `/attendance/schedules/${S.scheduleId}`;
for (const pos of [0, 1, 2, 3, 4])
  await hr('POST', `${scp}/placements`, { cyclePosition: pos, shiftId: S.shiftId });
await hr('POST', `${scp}/publication`, {
  expectedVersion: items(await hr('GET', '/attendance/schedules')).find(
    (s) => s.scheduleId === S.scheduleId,
  ).version,
});
await hr('POST', `${scp}/assignments`, {
  employmentId: S.employmentId,
  effectiveFrom: '2026-11-01',
});
S.attendancePolicyId = (
  await hr('POST', '/attendance/policies', {
    code: 'standard',
    name: { en: 'Standard attendance rules', ar: 'قواعد الحضور الأساسية' },
    effectiveFrom: '2000-01-01',
  })
).policyId;
await hr('POST', `/attendance/policies/${S.attendancePolicyId}/publication`, {
  expectedVersion: 1,
});
// --- Leave: the "Add the usual leave types" button, exactly as admin makeType does it
const DAY = 480,
  HOUR = 60;
const MH = ['line_manager', 'hr'],
  DMH = ['company_doctor', 'line_manager', 'hr'];
const usual = [
  {
    code: 'annual',
    name: { en: 'Annual leave', ar: 'إجازة سنوية' },
    unit: 'days',
    paid: true,
    steps: MH,
    limits: { maximumBackdateDays: 7 },
  },
  {
    code: 'sick',
    name: { en: 'Sick leave', ar: 'إجازة مرضية' },
    unit: 'days',
    paid: true,
    steps: DMH,
    documentBeyondMinutes: DAY,
    limits: { maximumPerYearMinutes: 14 * DAY, maximumBackdateDays: 30 },
  },
  {
    code: 'personal-hourly',
    name: { en: 'Personal leave (hours)', ar: 'مغادرة شخصية (بالساعات)' },
    unit: 'hours',
    paid: true,
    steps: MH,
    limits: {
      hourlyMinimumMinutes: 30,
      hourlyMaximumPerDayMinutes: 4 * HOUR,
      hourlyMaximumPerMonthMinutes: 8 * HOUR,
      maximumBackdateDays: 7,
    },
  },
];
S.leave = {};
for (const u of usual) {
  const t = await hr('POST', '/leave/types', {
    code: u.code,
    name: u.name,
    unit: u.unit,
    paidTreatmentCode: u.paid ? 'paid' : 'unpaid',
    accrues: u.unit === 'days',
    requiresAttachment: u.documentBeyondMinutes !== undefined,
  });
  await hr('POST', `/leave/types/${t.leaveTypeId}/publication`, { expectedVersion: 1 });
  const p = await hr('POST', '/leave/policies', {
    leaveTypeId: t.leaveTypeId,
    code: `${u.code}-rule`,
    name: u.name,
    effectiveFrom: today,
    approvalSteps: u.steps,
    limits: {
      halfDayPermitted: u.unit === 'days',
      hourlyPermitted: u.unit === 'hours',
      ...u.limits,
      ...(u.documentBeyondMinutes === undefined
        ? {}
        : { attachmentRequiredBeyondMinutes: u.documentBeyondMinutes }),
    },
  });
  await hr('POST', `/leave/policies/${p.leavePolicyId}/publication`, { expectedVersion: 1 });
  await hr('POST', `/leave/policies/${p.leavePolicyId}/assignments`, {
    scope: 'tenant',
    effectiveFrom: today,
  });
  S.leave[u.code] = { leaveTypeId: t.leaveTypeId, leavePolicyId: p.leavePolicyId };
}
save();
console.log(JSON.stringify(S.leave, null, 1));
