import { setup, at, recalc, day, show, asTenant, TENANT_A, send, testClock } from './lib.ts';
const D = '2026-05-04';
await asTenant(TENANT_A, async () => {
  const { h, e } = await setup({ leave: 'none' });
  testClock.value = new Date('2026-05-05T09:00:00Z');
  const r: any = await send(h, {
    commandName: 'attendance.import-events',
    sourceName: 'gate-export',
    rows: [
      { employmentId: e, kind: 'clock_in', reportedAt: at(D, '08:00'), sourceReference: 'row-1' },
      { employmentId: e, kind: 'clock_out', reportedAt: at(D, '17:00'), sourceReference: 'row-2' },
    ],
  });
  show('IMP import result', r.ok ? r.value : r.error);
  await recalc(h);
  show('IMP imported yesterday 08:00-17:00', await day(h, e, D));
  const ev: any = await (
    await import('./lib.ts')
  ).ask(h, { queryName: 'attendance.read-day', employmentId: e, attendanceDate: D });
  show(
    'IMP stored occurredAt',
    ev.ok ? ev.value.events.map((x: any) => [x.kind, x.occurredAt, x.reportedAt]) : ev.error,
  );
});
