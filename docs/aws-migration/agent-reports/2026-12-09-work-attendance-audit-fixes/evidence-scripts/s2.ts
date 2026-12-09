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
  must,
  defineShift,
  testClock,
} from './lib.ts';
const D = '2026-05-04',
  N = '2026-05-05';
const night = { kind: 'night', start: '22:00', end: '06:00' };
await asTenant(TENANT_A, async () => {
  // S11 overnight 22:00 -> 06:00
  {
    const { h, e } = await setup({ leave: 'none', shift: night });
    await punch(h, e, 'clock_in', at(D, '22:00'));
    const o = await punch(h, e, 'clock_out', at(N, '06:00'));
    await recalc(h);
    show('S11 night: clock_out filed under', o.attendanceDate);
    show('S11 night D', await day(h, e, D));
    show('S11 night D+1', await day(h, e, N));
  }
  // F1 23:30 -> 07:30 on shift 23:30-07:30
  {
    const { h, e } = await setup({
      leave: 'none',
      shift: { kind: 'night', start: '23:30', end: '07:30' },
    });
    await punch(h, e, 'clock_in', at(D, '23:30'));
    await punch(h, e, 'clock_out', at(N, '07:30'));
    await recalc(h);
    show('F1b 23:30-07:30 D', await day(h, e, D));
    show('F1b D+1', await day(h, e, N));
  }
  // F1 consecutive nights: D 22-06, D+1 22-06
  {
    const { h, e } = await setup({ leave: 'none', shift: night });
    await punch(h, e, 'clock_in', at(D, '22:00'));
    await punch(h, e, 'clock_out', at(N, '06:00'));
    await punch(h, e, 'clock_in', at(N, '22:00'));
    await punch(h, e, 'clock_out', at('2026-05-06', '06:00'));
    await recalc(h);
    show('F1c consecutive D+1', await day(h, e, N));
  }
  // F1 HR correction: add clock_out 06:00 next day for D
  {
    const { h, e } = await setup({ leave: 'none', shift: night });
    await punch(h, e, 'clock_in', at(D, '22:00'));
    await recalc(h);
    testClock.value = new Date('2026-05-06T08:00:00Z');
    const r: any = await send(h, {
      commandName: 'attendance.correct-directly',
      employmentId: e,
      attendanceDate: D,
      kind: 'add_event',
      proposedKind: 'clock_out',
      proposedOccurredAt: at(N, '06:00'),
      reasonCode: 'forgot-punch',
      justification: 'Forgot to punch out at 06:00',
    });
    show('F1d HR adds 06:00 out for D: result', r.ok ? r.value : r.error);
    await recalc(h);
    show('F1d after correction D', await day(h, e, D));
    show('F1d after correction D+1', await day(h, e, N));
  }
  // F1 overnight with break crossing midnight; S12
  {
    const { h, e } = await setup({
      leave: 'none',
      shift: {
        kind: 'night',
        start: '22:00',
        end: '06:00',
        segments: [
          { kind: 'work', start: '22:00', end: '06:00' },
          { kind: 'break', start: '23:45', end: '00:15' },
        ],
      },
    });
    await punch(h, e, 'clock_in', at(D, '22:00'));
    await punch(h, e, 'break_start', at(D, '23:45'));
    await punch(h, e, 'break_end', at(N, '00:15'));
    await punch(h, e, 'clock_out', at(N, '06:00'));
    await recalc(h);
    show('S12 night+break D', await day(h, e, D));
    show('S12 night+break D+1', await day(h, e, N));
  }
  // S12b night with break before midnight
  {
    const { h, e } = await setup({
      leave: 'none',
      shift: {
        kind: 'night',
        start: '22:00',
        end: '06:00',
        segments: [
          { kind: 'work', start: '22:00', end: '06:00' },
          { kind: 'break', start: '02:00', end: '02:30' },
        ],
      },
    });
    await punch(h, e, 'clock_in', at(D, '22:00'));
    await punch(h, e, 'break_start', at(N, '02:00'));
    await punch(h, e, 'break_end', at(N, '02:30'));
    await punch(h, e, 'clock_out', at(N, '06:00'));
    await recalc(h);
    show('S12b break 02:00 D', await day(h, e, D));
    show('S12b D+1', await day(h, e, N));
  }
  // S13 absent, leave says none
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(N, '08:00')); // creates nothing for D
    await recalc(h);
    show('S13 absent no-leave D (no punch => no day?)', await day(h, e, D));
  }
  // S13b absent: force day by recalculating explicit date after a dummy correction? use reconcile-leave
  {
    const { h, e } = await setup({ leave: 'none' });
    const r: any = await send(h, {
      commandName: 'attendance.reconcile-leave',
      employmentId: e,
      from: D,
      to: D,
    });
    show('S13b reconcile-leave result', r.ok ? r.value : r.error);
    await recalc(h);
    show('S13b absent no-leave D', await day(h, e, D));
  }
  // S14 absent, leave unknown
  {
    const { h, e } = await setup({});
    const r: any = await send(h, {
      commandName: 'attendance.reconcile-leave',
      employmentId: e,
      from: D,
      to: D,
    });
    await recalc(h);
    show('S14 absent leave unknown', await day(h, e, D));
  }
  // S15 approved full-day leave
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D);
    await send(h, { commandName: 'attendance.reconcile-leave', employmentId: e, from: D, to: D });
    await recalc(h);
    show('S15 full-day leave, first calc', await day(h, e, D));
    await recalc(h, e, D);
    show('S15 full-day leave, 2nd explicit recalc', await day(h, e, D));
  }
  // S16 partial leave 4h (240) + worked 08:00-13:00
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D, 240);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '13:00'));
    await recalc(h);
    show('S16 partial leave 240 + 300 worked', await day(h, e, D));
  }
  // S16b partial leave 240, worked full day 08-17
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D, 240);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S16b partial leave 240 + full 540 worked', await day(h, e, D));
  }
  // S15c full-day leave but employee also worked
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S15c full leave AND worked 540', await day(h, e, D));
  }
});
