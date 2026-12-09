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
  assign,
  testClock,
  definePolicy,
} from './lib.ts';
const D = '2026-05-04',
  N = '2026-05-05';
const approve = async (h: any, e: string, d: string) => {
  const r: any = await ask(h, {
    queryName: 'attendance.read-day',
    employmentId: e,
    attendanceDate: d,
  });
  const v = r.value.day;
  const a: any = await send(h, {
    commandName: 'attendance.approve-day',
    attendanceDayId: v.attendanceDayId,
    expectedVersion: v.version,
  });
  return a.ok ? a.value : a.error;
};
await asTenant(TENANT_A, async () => {
  // S27 schedule change mid-month: 08-17 until 05-10, then 10-19 from 05-11
  {
    const { h, e, scheduleId } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    const late = await defineShift(h, { start: '10:00', end: '19:00' });
    const s2 = await defineSchedule(h, late);
    const r: any = await send(h, {
      commandName: 'attendance.assign-schedule',
      employmentId: e,
      scheduleId: s2,
      effectiveFrom: '2026-05-11',
    });
    show('S27 assign 2nd schedule while 1st open-ended', r.ok ? r.value : r.error);
    await punch(h, e, 'clock_in', at('2026-05-11', '10:00'));
    await punch(h, e, 'clock_out', at('2026-05-11', '19:00'));
    await recalc(h);
    show('S27 day on 05-04 (old)', await day(h, e, D));
    show('S27 day on 05-11', await day(h, e, '2026-05-11'));
  }
  // S28 approval then correction
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S28 approve', await approve(h, e, D));
    show('S28 approved day', await day(h, e, D));
    const r0 = await recalc(h, e, D);
    show('S28a explicit recalc of approved unchanged day', r0);
    show('S28a state after', (await day(h, e, D)).state + ' ' + (await day(h, e, D)).exc);
    show('S28 re-approve', await approve(h, e, D));
    testClock.value = new Date('2026-05-06T08:00:00Z');
    const ev: any = await ask(h, {
      queryName: 'attendance.read-day',
      employmentId: e,
      attendanceDate: D,
    });
    const out = ev.value.events.find((x: any) => x.kind === 'clock_out');
    const c: any = await send(h, {
      commandName: 'attendance.correct-directly',
      employmentId: e,
      attendanceDate: D,
      kind: 'amend_event',
      targetEventId: out.eventId,
      proposedKind: 'clock_out',
      proposedOccurredAt: at(D, '18:00'),
      reasonCode: 'late-shift',
      justification: 'stayed to 18:00',
    });
    show('S28 HR amend out 17:00->18:00 after approval', c.ok ? c.value.state : c.error);
    show('S28 day after correction', await day(h, e, D));
  }
  // S29 freeze then correction then refreeze
  {
    const { h, e } = await setup({ leave: 'none' });
    for (const d of ['2026-05-03', D, N]) {
      await punch(h, e, 'clock_in', at(d, '08:00'));
      await punch(h, e, 'clock_out', at(d, '17:00'));
    }
    await recalc(h);
    await approve(h, e, D);
    testClock.value = new Date('2026-06-01T08:00:00Z');
    const f: any = await send(h, {
      commandName: 'attendance.freeze-period',
      employmentId: e,
      periodStart: '2026-05-01',
      periodEnd: '2026-05-31',
    });
    show('S29 freeze (1 of 3 days approved)', f.ok ? f.value : f.error);
    show('S29 approved day after freeze', (await day(h, e, D)).state);
    const ev: any = await ask(h, {
      queryName: 'attendance.read-day',
      employmentId: e,
      attendanceDate: D,
    });
    const out = ev.value.events.find((x: any) => x.kind === 'clock_out');
    const c: any = await send(h, {
      commandName: 'attendance.correct-directly',
      employmentId: e,
      attendanceDate: D,
      kind: 'amend_event',
      targetEventId: out.eventId,
      proposedKind: 'clock_out',
      proposedOccurredAt: at(D, '19:00'),
      reasonCode: 'late-shift',
      justification: 'stayed to 19:00',
    });
    show('S29 correction on LOCKED day', c.ok ? c.value.state : c.error);
    show('S29 locked day after correction', await day(h, e, D));
    const f2: any = await send(h, {
      commandName: 'attendance.freeze-period',
      employmentId: e,
      periodStart: '2026-05-01',
      periodEnd: '2026-05-31',
    });
    show('S29 re-freeze', f2.ok ? f2.value : f2.error);
    const snaps: any = await ask(h, {
      queryName: 'attendance.read-snapshots',
      periodStart: '2026-05-01',
      periodEnd: '2026-05-31',
    });
    show(
      'S29 snapshots',
      snaps.value.map((s: any) => ({
        seq: s.sequence,
        worked: s.workedMinutes,
        ot: s.overtimeCandidateMinutes,
        unpaid: s.unpaidMinutes,
        abs: s.absenceMinutes,
        digest: s.inputsDigest,
      })),
    );
  }
  // Freeze with blocking exception & unrecalculated
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await recalc(h);
    const f: any = await send(h, {
      commandName: 'attendance.freeze-period',
      employmentId: e,
      periodStart: '2026-05-01',
      periodEnd: '2026-05-31',
    });
    show('FZ freeze with open missing_clock_out', f.ok ? f.value : f.error);
  }
  // S30a unscheduled employee (UTC default) punching 01:30 Amman
  {
    const { h, e } = await setup({ leave: 'none', noSchedule: true });
    const p = await punch(h, e, 'clock_in', at(D, '01:30'));
    show('S30a no schedule, 01:30 Amman filed under', p.attendanceDate + ' zone ' + p.zone);
    await punch(h, e, 'clock_out', at(D, '09:30'));
    await recalc(h);
    show('S30a no-schedule day 05-03', await day(h, e, '2026-05-03'));
    show('S30a no-schedule day 05-04', await day(h, e, D));
    const w: any = await ask(h, {
      queryName: 'attendance.expected-working-days',
      employmentId: e,
      from: D,
      to: '2026-05-10',
    });
    show(
      'S30a working-days for unscheduled employee',
      w.value.days.map((d: any) => d.dayKind).join(','),
    );
  }
});
