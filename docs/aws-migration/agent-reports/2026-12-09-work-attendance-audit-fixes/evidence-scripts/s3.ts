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
const rosterShift = async (h: any, e: string, d: string, shiftId: string) => {
  const r: any = await send(h, {
    commandName: 'attendance.roster',
    employmentId: e,
    onDate: d,
    kind: 'shift',
    shiftId,
  });
  if (!r.ok) throw new Error(JSON.stringify(r.error));
};
await asTenant(TENANT_A, async () => {
  {
    const { h, e, shiftId } = await setup({ leave: 'none' });
    await rosterShift(h, e, D, shiftId!);
    await recalc(h);
    show('S13 absent, leave none (day via roster)', await day(h, e, D));
  }
  {
    const { h, e, shiftId } = await setup({});
    await rosterShift(h, e, D, shiftId!);
    await recalc(h);
    show('S14 absent, leave unknown', await day(h, e, D));
  }
  {
    const { h, e, shiftId } = await setup({ leave: 'none' });
    h.leave.approve(D);
    await rosterShift(h, e, D, shiftId!);
    await recalc(h);
    show('S15 full-day leave, 1st calc', await day(h, e, D));
    const r = await recalc(h, e, D);
    show('S15 2nd explicit recalc outcome', r);
    show('S15 full-day leave, 2nd calc', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S15c full leave AND worked 540 (1st)', await day(h, e, D));
    await recalc(h, e, D);
    show('S15c (2nd calc)', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D, 240);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '13:00'));
    await recalc(h);
    show('S16 partial leave 240 + 300 worked', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    h.leave.approve(D, 240);
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S16b partial leave 240 + 540 worked', await day(h, e, D));
  }
  // S17 rest day work (Friday 2026-05-08, schedule rest)
  {
    const { h, e } = await setup({ leave: 'none' });
    const F = '2026-05-08';
    await punch(h, e, 'clock_in', at(F, '09:00'));
    await punch(h, e, 'clock_out', at(F, '13:00'));
    await recalc(h);
    show('S17 work on schedule rest day (Fri)', await day(h, e, F));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    const F = '2026-05-08';
    must(
      await send(h, { commandName: 'attendance.roster', employmentId: e, onDate: F, kind: 'rest' }),
      'roster rest',
    );
    await punch(h, e, 'clock_in', at(F, '09:00'));
    await punch(h, e, 'clock_out', at(F, '13:00'));
    await recalc(h);
    show('S17b work on rostered rest day', await day(h, e, F));
  }
  // S18 holiday via roster
  {
    const { h, e } = await setup({ leave: 'none' });
    must(
      await send(h, {
        commandName: 'attendance.roster',
        employmentId: e,
        onDate: D,
        kind: 'holiday',
        reasonCode: 'labour-day',
      }),
      'roster holiday',
    );
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S18 work on rostered holiday', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at('2026-05-25', '08:00'));
    await punch(h, e, 'clock_out', at('2026-05-25', '17:00'));
    await recalc(h);
    show('S18b Independence Day 25 May, no roster', await day(h, e, '2026-05-25'));
  }
  // S19 multiple shifts in a day: split shift 08-12 & 16-20
  {
    const { h, e } = await setup({
      leave: 'none',
      shift: {
        kind: 'split',
        start: '08:00',
        end: '20:00',
        expected: 480,
        segments: [
          { kind: 'work', start: '08:00', end: '12:00' },
          { kind: 'work', start: '16:00', end: '20:00' },
        ],
      },
    });
    for (const [k, t] of [
      ['clock_in', '08:00'],
      ['clock_out', '12:00'],
      ['clock_in', '16:00'],
      ['clock_out', '20:00'],
    ])
      await punch(h, e, k, at(D, t));
    await recalc(h);
    show('S19 split 08-12 + 16-20', await day(h, e, D));
  }
  {
    const { h, e } = await setup({
      leave: 'none',
      shift: {
        kind: 'split',
        start: '08:00',
        end: '20:00',
        segments: [
          { kind: 'work', start: '08:00', end: '12:00' },
          { kind: 'work', start: '16:00', end: '20:00' },
        ],
      },
    });
    for (const [k, t] of [
      ['clock_in', '08:00'],
      ['clock_out', '12:00'],
      ['clock_in', '16:00'],
      ['clock_out', '20:00'],
    ])
      await punch(h, e, k, at(D, t));
    await recalc(h);
    show('S19b split, expected not authored', await day(h, e, D));
  }
  // S20 missing clock-out / S21 missing clock-in
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_in', at(D, '08:00'));
    await recalc(h);
    show('S20 missing clock-out', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    await punch(h, e, 'clock_out', at(D, '17:00'));
    await recalc(h);
    show('S21 missing clock-in', await day(h, e, D));
  }
  // multiple clock-ins / outs
  {
    const { h, e } = await setup({ leave: 'none' });
    for (const [k, t] of [
      ['clock_in', '08:00'],
      ['clock_in', '08:05'],
      ['clock_out', '17:00'],
    ])
      await punch(h, e, k, at(D, t));
    await recalc(h);
    show('P1 two clock-ins, one out', await day(h, e, D));
  }
  {
    const { h, e } = await setup({ leave: 'none' });
    for (const [k, t] of [
      ['clock_in', '08:00'],
      ['clock_out', '16:59'],
      ['clock_out', '17:00'],
    ])
      await punch(h, e, k, at(D, t));
    await recalc(h);
    show('P2 one in, two clock-outs', await day(h, e, D));
  }
});
