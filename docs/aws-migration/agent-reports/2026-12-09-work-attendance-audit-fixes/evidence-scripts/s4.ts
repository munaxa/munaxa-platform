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
} from './lib.ts';
const D = '2026-05-04',
  N = '2026-05-05';
await asTenant(TENANT_A, async () => {
  // S22 duplicates
  {
    const { h, e } = await setup({ leave: 'none' });
    const a = await punch(h, e, 'clock_in', at(D, '08:00'), { idempotencyKey: 'tap-1' });
    const b = await punch(h, e, 'clock_in', at(D, '08:00'), { idempotencyKey: 'tap-1' });
    show('S22a same key twice: same id / alreadyRecorded', [
      a.eventId === b.eventId,
      b.alreadyRecorded,
    ]);
    const c = await punch(h, e, 'clock_in', at(D, '08:00:30'.slice(0, 5)), {
      deviceReference: 'gate-2',
    });
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S22b 08:00 key + 08:00 gate-2 + out', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    // no key, device retry: same reportedAt, same device -> digest key equal
    const a = await punch(h, e, 'clock_in', at(D, '08:00'), { deviceReference: 'gate-1' });
    const b = await punch(
      h,
      e,
      'clock_in',
      at(D, '08:00'),
      { deviceReference: 'gate-1' },
      new Date(at(D, '08:00').getTime() + 20000),
    );
    show('S22c no key, same device resend 20s later', [a.eventId === b.eventId, b.alreadyRecorded]);
    const c = await punch(h, e, 'clock_in', new Date(at(D, '08:00').getTime() + 30000), {
      deviceReference: 'gate-1',
    });
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S22d +30s second press same device (window 60s)', await day(h, e, D));
  }
  // idempotency key collision across employees
  {
    const { h, e } = await setup({ leave: 'none' });
    const e2 = h.employment.add({}).employmentId;
    const a = await punch(h, e, 'clock_in', at(D, '08:00'), { idempotencyKey: 'batch-0001' });
    const b = await punch(h, e2, 'clock_in', at(D, '08:30'), { idempotencyKey: 'batch-0001' });
    show('K1 same key, other employee: returned employment = first?', [
      b.employmentId === e,
      b.alreadyRecorded,
    ]);
    const k = await punch(h, e, 'clock_out', at(D, '17:00'), { idempotencyKey: 'batch-0001' });
    show('K2 same key, same emp, different kind (out) swallowed?', [
      k.eventId === a.eventId,
      k.alreadyRecorded,
    ]);
  }
  // S23 out of order
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await punch(h, e, 'clock_in', at(D, '08:00'), {}, at(D, '08:00'));
    await recalc(h);
    show('S23 out-of-order arrival', await day(h, e, D));
  }
  // S24 offline: clock_out tapped 17:00 D, uploaded 08:00 D+1
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(D, '08:00'));
    const o = await punch(
      h,
      e,
      'clock_out',
      at(D, '17:00'),
      { capturedOffline: true, idempotencyKey: 'offline-1' },
      at(N, '08:00'),
    );
    show('S24 offline event stored', {
      attendanceDate: o.attendanceDate,
      occurredAt: o.occurredAt,
      skew: o.clockSkewSeconds,
    });
    await recalc(h);
    show('S24 offline clock-out next morning, D', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    const i = await punch(
      h,
      e,
      'clock_in',
      at(D, '08:00'),
      { capturedOffline: true },
      at(D, '08:06'),
    );
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S24b offline in uploaded 6 min later', { stored: i.occurredAt, ...(await day(h, e, D)) });
  }
  // S25 join mid-month (start 2026-05-15) ; punches before start
  {
    const { h, e } = await setup({ leave: 'none', employment: { startDate: '2026-05-15' } });
    const r: any = await send(h, {
      commandName: 'attendance.record-event',
      employmentId: e,
      kind: 'clock_in',
      source: 'device',
      reportedAt: at('2026-05-11', '08:00'),
    });
    show('S25 punch before start date accepted?', r.ok ? r.value.attendanceDate : r.error);
    await punch(h, e, 'clock_out', at('2026-05-11', '17:00'));
    await recalc(h);
    show('S25 day before employment start', await day(h, e, '2026-05-11'));
  }
  // S26 terminate 2026-05-20, punch on 21st
  {
    const { h, e } = await setup({ leave: 'none' });
    h.employment.end(e, '2026-05-20');
    const r: any = await send(h, {
      commandName: 'attendance.record-event',
      employmentId: e,
      kind: 'clock_in',
      source: 'device',
      reportedAt: at('2026-05-21', '08:00'),
    });
    show('S26 punch after end date', r.ok ? 'ACCEPTED' : r.error);
    const r2: any = await send(h, {
      commandName: 'attendance.record-event',
      employmentId: e,
      kind: 'clock_in',
      source: 'device',
      reportedAt: new Date('2026-05-20T22:30:00Z'),
    });
    show(
      'S26b punch 01:30 Amman 21 May (22:30Z 20 May)',
      r2.ok ? { accepted: true, date: r2.value.attendanceDate } : r2.error,
    );
  }
});
