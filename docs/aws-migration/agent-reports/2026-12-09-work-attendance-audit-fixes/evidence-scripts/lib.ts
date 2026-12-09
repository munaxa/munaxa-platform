import { uuidV7 } from '@work/kernel';
import {
  harnessFor,
  asTenant,
  send,
  ask,
  testClock,
  TENANT_A,
  type Harness,
} from '/tmp/audit/ws/packages/modules/attendance/src/application/attendance-test-harness.ts';

export const ZONE = 'Asia/Amman';
export { asTenant, TENANT_A, testClock, send, ask };
export type { Harness };

export const must = <T>(r: any, what: string): T => {
  if (!r.ok) throw new Error(`${what}: ${JSON.stringify(r.error)}`);
  return r.value;
};

export interface Seg {
  kind: 'work' | 'break';
  start: string;
  end: string;
  paid?: boolean;
}
export interface ShiftSpec {
  kind?: string;
  start: string;
  end: string;
  segments?: Seg[];
  flex?: number;
  coreStart?: string;
  coreEnd?: string;
  graceIn?: number;
  graceOut?: number;
  expected?: number;
}

export const defineShift = async (h: Harness, s: ShiftSpec): Promise<string> => {
  const { shiftId } = must<any>(
    await send(h, {
      commandName: 'attendance.define-shift',
      code: `s-${uuidV7().slice(-12)}`,
      name: { en: 'S', ar: 'و' },
      kind: s.kind ?? 'fixed',
      startLocal: s.start,
      endLocal: s.end,
      ...(s.flex === undefined ? {} : { flexWindowMinutes: s.flex }),
      ...(s.coreStart === undefined
        ? {}
        : { coreStartLocal: s.coreStart, coreEndLocal: s.coreEnd }),
      ...(s.graceIn === undefined ? {} : { graceInMinutes: s.graceIn }),
      ...(s.graceOut === undefined ? {} : { graceOutMinutes: s.graceOut }),
      ...(s.expected === undefined ? {} : { expectedMinutes: s.expected }),
    }),
    'define shift',
  );
  const segs = s.segments ?? [{ kind: 'work', start: s.start, end: s.end }];
  let i = 1;
  for (const g of segs)
    must(
      await send(h, {
        commandName: 'attendance.add-shift-segment',
        shiftId,
        sequence: i++,
        kind: g.kind,
        startLocal: g.start,
        endLocal: g.end,
        ...(g.paid === undefined ? {} : { paid: g.paid }),
      }),
      'segment',
    );
  must(
    await send(h, { commandName: 'attendance.publish-shift', shiftId, expectedVersion: 1 }),
    'publish shift',
  );
  return shiftId;
};

export const definePolicy = async (h: Harness, over: Record<string, unknown> = {}) => {
  const { policyId } = must<any>(
    await send(h, {
      commandName: 'attendance.define-policy',
      code: `p-${uuidV7().slice(-12)}`,
      name: { en: 'P', ar: 'س' },
      effectiveFrom: '2026-01-01',
      ...over,
    }),
    'policy',
  );
  must(
    await send(h, { commandName: 'attendance.publish-policy', policyId, expectedVersion: 1 }),
    'publish policy',
  );
  return policyId;
};

// 7-day cycle anchored Sunday 2026-05-03; positions 0..4 = Sun..Thu working (Jordan week), Fri/Sat rest
export const defineSchedule = async (
  h: Harness,
  shiftId: string,
  zone = ZONE,
  places = [0, 1, 2, 3, 4],
  anchor = '2026-05-03',
) => {
  const { scheduleId } = must<any>(
    await send(h, {
      commandName: 'attendance.define-schedule',
      code: `c-${uuidV7().slice(-12)}`,
      name: { en: 'C', ar: 'ج' },
      zone,
      cycleLengthDays: 7,
      cycleAnchorDate: anchor,
    }),
    'schedule',
  );
  for (const p of places)
    must(
      await send(h, {
        commandName: 'attendance.place-shift',
        scheduleId,
        cyclePosition: p,
        shiftId,
      }),
      'place',
    );
  must(
    await send(h, { commandName: 'attendance.publish-schedule', scheduleId, expectedVersion: 1 }),
    'publish schedule',
  );
  return scheduleId;
};

export const assign = async (
  h: Harness,
  employmentId: string,
  scheduleId: string,
  from = '2026-01-01',
  to?: string,
) =>
  must<any>(
    await send(h, {
      commandName: 'attendance.assign-schedule',
      employmentId,
      scheduleId,
      effectiveFrom: from,
      ...(to ? { effectiveTo: to } : {}),
    }),
    'assign',
  );

export const setup = async (opts: {
  shift?: ShiftSpec;
  policy?: Record<string, unknown>;
  zone?: string;
  employment?: Record<string, unknown>;
  noSchedule?: boolean;
  leave?: 'unknown' | 'none';
}) => {
  const h = harnessFor(TENANT_A);
  testClock.value = new Date('2026-05-01T06:00:00Z');
  await definePolicy(h, opts.policy ?? {});
  const emp = h.employment.add({ startDate: '2026-01-01', ...(opts.employment ?? {}) } as any);
  let shiftId: string | undefined, scheduleId: string | undefined;
  if (!opts.noSchedule) {
    shiftId = await defineShift(h, opts.shift ?? { start: '08:00', end: '17:00' });
    scheduleId = await defineSchedule(h, shiftId, opts.zone ?? ZONE);
    await assign(
      h,
      emp.employmentId,
      scheduleId,
      (opts.employment?.startDate as string) ?? '2026-01-01',
    );
  }
  if (opts.leave === 'none') h.leave.noLeave();
  return { h, e: emp.employmentId, shiftId, scheduleId };
};

/** local wall-clock in zone -> instant (Amman is fixed UTC+3 since Oct 2022). */
export const at = (date: string, time: string, zone = ZONE): Date => {
  if (zone === ZONE) return new Date(`${date}T${time}:00+03:00`);
  throw new Error('use explicit instant for other zones');
};

export const punch = async (
  h: Harness,
  e: string,
  kind: string,
  when: Date,
  extra: Record<string, unknown> = {},
  serverAt?: Date,
) => {
  testClock.value = serverAt ?? when;
  return must<any>(
    await send(h, {
      commandName: 'attendance.record-event',
      employmentId: e,
      kind,
      source: 'device',
      reportedAt: when,
      ...extra,
    }),
    `punch ${kind}`,
  );
};

export const recalc = async (h: Harness, e?: string, d?: string) =>
  must<any>(
    await send(h, {
      commandName: 'attendance.recalculate',
      ...(e ? { employmentId: e, attendanceDate: d } : {}),
    }),
    'recalc',
  );

export const day = async (h: Harness, e: string, d: string) => {
  const r: any = await ask(h, {
    queryName: 'attendance.read-day',
    employmentId: e,
    attendanceDate: d,
  });
  if (!r.ok) return { missing: true, error: r.error };
  const v = r.value.day;
  return {
    date: d,
    kind: v.dayKind,
    state: v.state,
    exp: v.expectedMinutes,
    worked: v.workedMinutes,
    brk: v.breakMinutesTaken,
    paidBrk: v.paidBreakMinutes,
    reg: v.regularCandidateMinutes,
    ot: v.overtimeCandidateMinutes,
    unpaid: v.unpaidMinutes,
    abs: v.absenceMinutes,
    leave: `${v.leaveState}/${v.leaveMinutes}`,
    exc: r.value.exceptions
      .filter((x: any) => x.state === 'open')
      .map((x: any) => `${x.kind}:${x.severity}${x.minutes === undefined ? '' : ':' + x.minutes}`)
      .join(','),
    events: r.value.events.length,
  };
};
export const show = (label: string, o: unknown) => console.log(label.padEnd(44), JSON.stringify(o));
