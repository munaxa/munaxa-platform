import { calculate } from '/tmp/audit/ws/packages/modules/attendance/src/domain/calculation.ts';
import { roundMinutes } from '/tmp/audit/ws/packages/modules/attendance/src/domain/attendance-policy.ts';
import {
  shiftBoundsOn,
  instantAt,
  offsetMinutesAt,
} from '/tmp/audit/ws/packages/modules/attendance/src/domain/zoned-time.ts';
import {
  setup,
  punch,
  at,
  recalc,
  day,
  show,
  asTenant,
  TENANT_A,
  send,
  ask,
  must,
  defineShift,
  defineSchedule,
} from './lib.ts';
const pol = (mode: string, step: number, extra: any = {}) =>
  ({
    id: 'p',
    tenantId: 't',
    code: 'p',
    name: { en: 'p', ar: 'p' },
    source: 'tenant',
    roundingMinutes: step,
    roundingMode: mode,
    lateToleranceMinutes: 0,
    earlyDepartureToleranceMinutes: 0,
    duplicateWindowSeconds: 60,
    clockSkewToleranceSeconds: 300,
    overtimeThresholdMinutes: 0,
    overtimeRequiresApproval: false,
    absenceBlocksApproval: false,
    status: 'published',
    effectiveFrom: '2026-01-01',
    versionNumber: 1,
    metadata: {},
    version: 1,
    ...extra,
  }) as any;
// Finding 6 rounding table on 527 raw minutes and boundary 7.5
const rows: any[] = [];
for (const mode of ['down', 'up', 'nearest'])
  for (const step of [1, 5, 10, 15])
    rows.push(
      `${mode}/${step}: 527->${roundMinutes(527, pol(mode, step))} 532->${roundMinutes(532, pol(mode, step))} 547->${roundMinutes(547, pol(mode, step))} 7->${roundMinutes(7, pol(mode, step))} 8->${roundMinutes(8, pol(mode, step))}`,
    );
console.log('F6 roundMinutes:\n  ' + rows.join('\n  '));
const shift = {
  id: 's',
  tenantId: 't',
  code: 's',
  name: { en: 's', ar: 's' },
  kind: 'fixed',
  startLocal: '08:00',
  endLocal: '17:00',
  crossesMidnight: false,
  graceInMinutes: 0,
  graceOutMinutes: 0,
  expectedMinutes: 540,
  status: 'published',
  versionNumber: 1,
  metadata: {},
  version: 1,
} as any;
const ev = (id: string, kind: string, iso: string) => ({ id, kind, occurredAt: new Date(iso) });
const base = (events: any[], policy: any, sh = shift, date = '2026-05-04', zone = 'Asia/Amman') =>
  calculate({
    attendanceDate: date,
    events,
    expectation: {
      dayKind: 'working',
      zone,
      shift: sh,
      segments: [
        {
          id: 'w',
          tenantId: 't',
          shiftId: 's',
          sequence: 1,
          kind: 'work',
          startLocal: sh.startLocal,
          endLocal: sh.endLocal,
          paid: true,
          version: 1,
        },
      ],
    },
    policy,
    leave: { state: 'none', minutes: 0 },
    wasApproved: false,
  });
const r1 = base(
  [ev('a', 'clock_in', '2026-05-04T05:07:00Z'), ev('b', 'clock_out', '2026-05-04T14:14:00Z')],
  pol('nearest', 15),
);
show('F6 in 08:07 out 17:14 raw=547 nearest/15', {
  worked: r1.workedMinutes,
  reg: r1.regularCandidateMinutes,
  ot: r1.overtimeCandidateMinutes,
  abs: r1.absenceMinutes,
  rawStored: Object.keys(r1).filter((k) => /raw/i.test(k)),
});
const r2 = base(
  [ev('a', 'clock_in', '2026-05-04T05:07:00Z'), ev('b', 'clock_out', '2026-05-04T14:00:00Z')],
  pol('up', 15),
);
show('F6 in 08:07 out 17:00 raw=533 up/15', {
  worked: r2.workedMinutes,
  abs: r2.absenceMinutes,
  late: r2.exceptions.map((x) => x.kind + ':' + (x.minutes ?? '')),
});
const r3 = base(
  [ev('a', 'clock_in', '2026-05-04T05:00:00Z'), ev('b', 'clock_out', '2026-05-04T14:08:00Z')],
  pol('nearest', 15),
);
show('F6 out 17:08 raw=548 nearest/15 (8 min OT rounds into 15)', {
  worked: r3.workedMinutes,
  ot: r3.overtimeCandidateMinutes,
});
// S30 DST: Europe/London night shift 22:00-06:00 on 2026-03-28 (clocks forward 01:00 UTC 29 Mar)
const ln = {
  ...shift,
  kind: 'night',
  startLocal: '22:00',
  endLocal: '06:00',
  crossesMidnight: true,
  expectedMinutes: 480,
};
const b = shiftBoundsOn('2026-03-28', '22:00', '06:00', 'Europe/London');
const r4 = base(
  [ev('a', 'clock_in', b.startAt.toISOString()), ev('b', 'clock_out', b.endAt.toISOString())],
  pol('none', 0),
  ln,
  '2026-03-28',
  'Europe/London',
);
show('S30 London DST night (domain, both punches given)', {
  start: b.startAt,
  end: b.endAt,
  worked: r4.workedMinutes,
  exp: r4.expectedMinutes,
  abs: r4.absenceMinutes,
});
const bA = shiftBoundsOn('2026-10-24', '22:00', '06:00', 'Europe/London');
const r5 = base(
  [ev('a', 'clock_in', bA.startAt.toISOString()), ev('b', 'clock_out', bA.endAt.toISOString())],
  pol('none', 0),
  ln,
  '2026-10-24',
  'Europe/London',
);
show('S30 London autumn night', {
  worked: r5.workedMinutes,
  exp: r5.expectedMinutes,
  ot: r5.overtimeCandidateMinutes,
});
show('S30 Amman offsets Jan/Jul 2026 (no DST expected)', [
  offsetMinutesAt(new Date('2026-01-15T12:00:00Z'), 'Asia/Amman'),
  offsetMinutesAt(new Date('2026-07-15T12:00:00Z'), 'Asia/Amman'),
]);
// S27 schedule change proper: end old on 05-10, assign new from 05-11
await asTenant(TENANT_A, async () => {
  const { h, e, scheduleId } = await setup({ leave: 'none' });
  await punch(h, e, 'clock_in', at('2026-05-11', '10:00'));
  await punch(h, e, 'clock_out', at('2026-05-11', '19:00'));
  await recalc(h);
  show('S27 before change, 05-11 (old 08-17)', await day(h, e, '2026-05-11'));
  const asg: any = await h.stores.assignments.forEmployment({ tenantId: TENANT_A } as any, e);
  const end: any = await send(h, {
    commandName: 'attendance.end-assignment',
    assignmentId: asg[0].id,
    effectiveTo: '2026-05-10',
    expectedVersion: asg[0].version,
  });
  const late = await defineShift(h, { start: '10:00', end: '19:00' });
  const s2 = await defineSchedule(h, late);
  const r: any = await send(h, {
    commandName: 'attendance.assign-schedule',
    employmentId: e,
    scheduleId: s2,
    effectiveFrom: '2026-05-11',
  });
  show('S27 end + assign results', [
    end.ok ? end.value.daysMarkedForRecalculation : end.error,
    r.ok ? r.value.daysMarkedForRecalculation : r.error,
  ]);
  await recalc(h);
  show('S27 after change, 05-11 (new 10-19)', await day(h, e, '2026-05-11'));
});
