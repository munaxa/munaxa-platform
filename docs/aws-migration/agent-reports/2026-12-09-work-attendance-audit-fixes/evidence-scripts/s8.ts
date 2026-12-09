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
  testClock,
} from './lib.ts';
const D = '2026-05-04';
const approve = async (h: any, e: string, d: string) => {
  const r: any = await ask(h, {
    queryName: 'attendance.read-day',
    employmentId: e,
    attendanceDate: d,
  });
  if (!r.ok) return r.error;
  const v = r.value.day;
  const a: any = await send(h, {
    commandName: 'attendance.approve-day',
    attendanceDayId: v.attendanceDayId,
    expectedVersion: v.version,
  });
  return a.ok ? a.value.state : a.error;
};
const openDays = async (h: any, e: string, from: string, to: string) => {
  const r: any = await send(h, {
    commandName: 'attendance.open-expected-days',
    employmentId: e,
    from,
    to,
  });
  return r.ok ? r.value : r.error;
};
await asTenant(TENANT_A, async () => {
  // S13 no-show, no leave: housekeeping opens the expected day
  {
    const { h, e } = await setup({ leave: 'none' });
    testClock.value = new Date('2026-05-05T06:00:00Z');
    show('S13 open-expected-days', await openDays(h, e, D, D));
    show('S13 absent no-leave D', await day(h, e, D));
  }
  // S14 no-show, leave unknown
  {
    const { h, e } = await setup({});
    testClock.value = new Date('2026-05-05T06:00:00Z');
    await openDays(h, e, D, D);
    show('S14 absent leave unknown', await day(h, e, D));
  }
  // S15 no-show on approved full-day leave
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D);
    testClock.value = new Date('2026-05-05T06:00:00Z');
    await openDays(h, e, D, D);
    show('S15 full-day leave, no punch', await day(h, e, D));
  }
  // Rest day is not opened
  {
    const { h, e } = await setup({ leave: 'none' });
    testClock.value = new Date('2026-05-09T06:00:00Z');
    show('S13c open Fri 05-08 (rest)', await openDays(h, e, '2026-05-08', '2026-05-08'));
    show('S13c rest day', await day(h, e, '2026-05-08'));
  }
  // S25 joiner: punch 4 days before start, server clock at punch time
  {
    const { h, e } = await setup({ leave: 'none', employment: { startDate: '2026-05-15' } });
    await punch(h, e, 'clock_in', at('2026-05-11', '08:00'));
    await punch(h, e, 'clock_out', at('2026-05-11', '17:00'));
    await recalc(h);
    show('S25 day before employment start', await day(h, e, '2026-05-11'));
  }
  // S26b leaver: punch 01:30 Amman 21 May, ended 20 May, server clock at punch time
  {
    const { h, e } = await setup({ leave: 'none' });
    h.employment.end(e, '2026-05-20');
    testClock.value = new Date('2026-05-20T22:30:00Z');
    const r: any = await send(h, {
      commandName: 'attendance.record-event',
      employmentId: e,
      kind: 'clock_in',
      source: 'device',
      reportedAt: new Date('2026-05-20T22:30:00Z'),
    });
    show(
      'S26b punch 01:30 Amman 21 May after end',
      r.ok ? { accepted: true, date: r.value.attendanceDate } : r.error,
    );
  }
  // S29 freeze a 3-day period with every day approved, then a correction on the frozen day
  {
    const { h, e } = await setup({ leave: 'none' });
    const days = ['2026-05-03', D, '2026-05-05'];
    for (const d of days) {
      await punch(h, e, 'clock_in', at(d, '08:00'));
      await punch(h, e, 'clock_out', at(d, '17:00'));
    }
    await recalc(h);
    testClock.value = new Date('2026-05-06T08:00:00Z');
    show('S29 approvals', await Promise.all(days.map((d) => approve(h, e, d))));
    const f: any = await send(h, {
      commandName: 'attendance.freeze-period',
      employmentId: e,
      periodStart: days[0],
      periodEnd: days[2],
    });
    show(
      'S29 freeze (all approved)',
      f.ok
        ? {
            seq: f.value.sequence,
            worked: f.value.workedMinutes,
            unapproved: f.value.daysUnapproved,
          }
        : f.error,
    );
    show('S29 frozen day state', (await day(h, e, D)).state);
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
    show('S29 correction on frozen day', c.ok ? c.value.state : c.error);
    const r0: any = await recalc(h, e, D);
    show('S29 explicit recalc of frozen day', r0);
    show('S29 frozen day after', await day(h, e, D));
  }
  // Missing day blocks freeze: one expected day never punched
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at('2026-05-03', '08:00'));
    await punch(h, e, 'clock_out', at('2026-05-03', '17:00'));
    await recalc(h);
    testClock.value = new Date('2026-05-06T08:00:00Z');
    await approve(h, e, '2026-05-03');
    const f: any = await send(h, {
      commandName: 'attendance.freeze-period',
      employmentId: e,
      periodStart: '2026-05-03',
      periodEnd: '2026-05-04',
    });
    show('FZ2 freeze with a no-show day', f.ok ? f.value : f.error);
    show('FZ2 no-show day now exists', await day(h, e, D));
  }
});
