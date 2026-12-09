import { setup, punch, at, recalc, day, show, asTenant, TENANT_A } from './lib.ts';
const D = '2026-05-04';
const run = async (label: string, opts: any, punches: [string, string, string?][]) => {
  await asTenant(TENANT_A, async () => {
    const { h, e } = await setup(opts);
    for (const [k, t, d] of punches) await punch(h, e, k, at(d ?? D, t));
    await recalc(h);
    show(label, await day(h, e, D));
  });
};
const brk30 = {
  start: '08:00',
  end: '17:00',
  segments: [
    { kind: 'work', start: '08:00', end: '17:00' },
    { kind: 'break', start: '12:00', end: '12:30' },
  ],
};
const brk30paid = {
  start: '08:00',
  end: '17:00',
  segments: [
    { kind: 'work', start: '08:00', end: '17:00' },
    { kind: 'break', start: '12:00', end: '12:30', paid: true },
  ],
};
const brk30exp = { ...brk30, expected: 510 };
const IO = (i: string, o: string): [string, string][] => [
  ['clock_in', i],
  ['clock_out', o],
];
const withBreak = (i: string, bs: string, be: string, o: string): [string, string][] => [
  ['clock_in', i],
  ['break_start', bs],
  ['break_end', be],
  ['clock_out', o],
];
await run('S1 normal 08-17 no break', { leave: 'none' }, IO('08:00', '17:00'));
await run(
  'S2 30m unpaid break (default expected)',
  { leave: 'none', shift: brk30 },
  withBreak('08:00', '12:00', '12:30', '17:00'),
);
await run(
  'S2b 30m unpaid break, expected=510 authored',
  { leave: 'none', shift: brk30exp },
  withBreak('08:00', '12:00', '12:30', '17:00'),
);
await run(
  'S2c 30m unpaid break, no break punches',
  { leave: 'none', shift: brk30 },
  IO('08:00', '17:00'),
);
await run(
  'S3 30m paid break',
  { leave: 'none', shift: brk30paid },
  withBreak('08:00', '12:00', '12:30', '17:00'),
);
await run('S4 10 min late', { leave: 'none' }, IO('08:10', '17:00'));
await run(
  'S4b 10 min late, grace 10',
  { leave: 'none', shift: { start: '08:00', end: '17:00', graceIn: 10 } },
  IO('08:10', '17:00'),
);
await run('S5 30 min late', { leave: 'none' }, IO('08:30', '17:00'));
await run('S6 leaves 30 min early', { leave: 'none' }, IO('08:00', '16:30'));
await run('S7 1h overtime', { leave: 'none' }, IO('08:00', '18:00'));
await run('S8 2h overtime', { leave: 'none' }, IO('08:00', '19:00'));
await run(
  'S8b 2h overtime, threshold 30',
  { leave: 'none', policy: { overtimeThresholdMinutes: 30 } },
  IO('08:00', '19:00'),
);
await run('S8c early arrival 07:00 + leave on time', { leave: 'none' }, IO('07:00', '17:00'));
const flex = {
  kind: 'flexible',
  start: '08:00',
  end: '17:00',
  flex: 60,
  coreStart: '10:00',
  coreEnd: '15:00',
};
await run(
  'S9 flex in 08:45-17:45 (within window)',
  { leave: 'none', shift: flex },
  IO('08:45', '17:45'),
);
await run(
  'S9b flex in 09:30-15:00 (in core rule, short)',
  { leave: 'none', shift: flex },
  IO('09:30', '15:00'),
);
await run(
  'S10 flex in 10:30-17:00 (after core start)',
  { leave: 'none', shift: flex },
  IO('10:30', '17:00'),
);
await run(
  'S10b flex in 09:59 - 16:00 (core end 15:00)',
  { leave: 'none', shift: flex },
  IO('09:59', '16:00'),
);
// Finding 2 variants
await run(
  'F2-1 brk30 leaves 16:30',
  { leave: 'none', shift: brk30 },
  withBreak('08:00', '12:00', '12:30', '16:30'),
);
await run(
  'F2-2 brk30 leaves 17:30',
  { leave: 'none', shift: brk30 },
  withBreak('08:00', '12:00', '12:30', '17:30'),
);
await run(
  'F2-3 brk30 works until 18:00',
  { leave: 'none', shift: brk30 },
  withBreak('08:00', '12:00', '12:30', '18:00'),
);
await run(
  'F2-4 brk30 takes 45 min break',
  { leave: 'none', shift: brk30 },
  withBreak('08:00', '12:00', '12:45', '17:00'),
);
await run('F2-5 brk30exp skips break', { leave: 'none', shift: brk30exp }, IO('08:00', '17:00'));
await run(
  'F2-6 paid brk takes 45 min',
  { leave: 'none', shift: brk30paid },
  withBreak('08:00', '12:00', '12:45', '17:00'),
);
const multi = {
  start: '08:00',
  end: '17:00',
  segments: [
    { kind: 'work', start: '08:00', end: '17:00' },
    { kind: 'break', start: '10:00', end: '10:15', paid: true },
    { kind: 'break', start: '12:00', end: '12:30' },
  ],
};
await run('F2-7 multiple breaks (15 paid + 30 unpaid)', { leave: 'none', shift: multi }, [
  ['clock_in', '08:00'],
  ['break_start', '10:00'],
  ['break_end', '10:15'],
  ['break_start', '12:00'],
  ['break_end', '12:30'],
  ['clock_out', '17:00'],
]);
await run('F2-9 break_start, no break_end', { leave: 'none', shift: brk30 }, [
  ['clock_in', '08:00'],
  ['break_start', '12:00'],
  ['clock_out', '17:00'],
]);
await run('F2-9b break_end, no break_start', { leave: 'none', shift: brk30 }, [
  ['clock_in', '08:00'],
  ['break_end', '12:30'],
  ['clock_out', '17:00'],
]);
await run('F2-10 reversed break (end before start)', { leave: 'none', shift: brk30 }, [
  ['clock_in', '08:00'],
  ['break_end', '12:00'],
  ['break_start', '12:30'],
  ['clock_out', '17:00'],
]);
