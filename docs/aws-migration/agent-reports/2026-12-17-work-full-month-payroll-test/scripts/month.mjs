import { clock, call } from './api.mjs';
import { S, save, items } from './lib.mjs';
import { appendFileSync } from 'node:fs';
const log = (...a) => {
  const l = a.join(' ');
  console.log(l);
  appendFileSync('/tmp/scn/month.log', l + '\n');
};
const at = (day, hhmm) => {
  const [h, m] = hhmm.split(':').map(Number);
  return new Date(Date.UTC(2026, 10, day, h - 3, m)).toISOString();
}; // Amman = UTC+3
const ok = (r) => r.status < 300;
async function leave(day, time, code, body, label) {
  await clock(at(day, time));
  const lt = S.leave[code].leaveTypeId;
  let r = await call('employee', 'POST', '/me/leave/requests', { leaveTypeId: lt, ...body });
  log(`${day} Nov ${time} employee asks ${label}:`, r.status, ok(r) ? '' : JSON.stringify(r.body));
  if (!ok(r)) return;
  const id = r.body.leaveRequestId;
  S.requests = { ...(S.requests ?? {}), [code]: id };
  r = await call('employee', 'POST', `/me/leave/requests/${id}/submission`, {
    expectedVersion: r.body.version ?? 1,
  });
  log(`  submit:`, r.status, ok(r) ? JSON.stringify(r.body).slice(0, 200) : JSON.stringify(r.body));
  for (let i = 0; i < 5; i++) {
    const chain = (await call('hr-admin', 'GET', `/leave/requests/${id}/approval-chain`)).body;
    const req = (await call('employee', 'GET', `/me/leave/requests/${id}`)).body;
    const st = req.state ?? req.request?.state;
    const ver = req.version ?? req.request?.version;
    log(`  now: ${st} (version ${ver}), waiting for: ${chain.awaiting ?? '-'}`);
    if (st !== 'pending_approval') break;
    const step = chain.awaiting;
    await clock(at(day, `${String(Number(time.split(':')[0]) + i + 1).padStart(2, '0')}:00`));
    let d;
    if (step === 'line_manager')
      d = await call('line-manager', 'POST', `/my-team/leave/requests/${id}/decision`, {
        decision: 'approved',
        expectedVersion: ver,
      });
    else if (step === 'company_doctor') {
      const tryHr = await call('hr-admin', 'POST', `/leave/requests/${id}/decision`, {
        decision: 'approved',
        expectedVersion: ver,
      });
      log(
        `  (check) can HR approve the doctor step instead? ${tryHr.status} ${tryHr.status < 300 ? '' : JSON.stringify(tryHr.body.detail)}`,
      );
      d =
        tryHr.status < 300
          ? tryHr
          : await call(
              'company-doctor',
              'POST',
              `/leave/approval-steps/company-doctor/requests/${id}/decision`,
              { decision: 'approved', expectedVersion: ver },
            );
    } else
      d = await call('hr-admin', 'POST', `/leave/requests/${id}/decision`, {
        decision: 'approved',
        expectedVersion: ver,
      });
    const who =
      { line_manager: 'manager Layla', company_doctor: 'company doctor', hr: 'HR' }[step] ?? step;
    log(
      `  ${who} approves: ${d.status} ${d.status < 300 ? JSON.stringify(d.body).slice(0, 120) : JSON.stringify(d.body)}`,
    );
    if (d.status >= 300) break;
  }
  save();
}
async function punch(day, time, kind) {
  await clock(at(day, time));
  const r = await call('employee', 'POST', '/me/attendance/events', {
    kind,
    clientKey: `nov-${day}-${kind.replace('_', '-')}-punch`,
  });
  if (!ok(r)) log(`${day} Nov ${time} ${kind} FAILED`, r.status, JSON.stringify(r.body));
  return r;
}
const workDays = [];
for (let d = 1; d <= 30; d++) {
  const wd = new Date(Date.UTC(2026, 10, d)).getUTCDay();
  if (wd !== 5 && wd !== 6) workDays.push(d);
}
log('working days', workDays.length, workDays.join(','));
for (let d = 1; d <= 30; d++) {
  if (d === 5)
    await leave(
      5,
      '10:00',
      'annual',
      {
        fromDate: '2026-11-10',
        toDate: '2026-11-10',
        portions: [{ onDate: '2026-11-10', portion: 'full_day' }],
        justification: 'Family matter',
      },
      'annual leave for Tue 10 Nov',
    );
  if (d === 18)
    await leave(
      18,
      '07:00',
      'sick',
      {
        fromDate: '2026-11-18',
        toDate: '2026-11-18',
        portions: [{ onDate: '2026-11-18', portion: 'full_day' }],
        justification: 'Flu',
      },
      'sick leave for Wed 18 Nov',
    );
  if (d === 22)
    await leave(
      22,
      '10:00',
      'personal-hourly',
      {
        fromDate: '2026-11-23',
        toDate: '2026-11-23',
        portions: [
          { onDate: '2026-11-23', portion: 'hours', startLocal: '14:00', endLocal: '17:00' },
        ],
        justification: 'Bank appointment',
      },
      '3 hours leave Mon 23 Nov 14:00-17:00',
    );
  if (!workDays.includes(d) || d === 10 || d === 18) continue;
  const i = await punch(d, '08:00', 'clock_in');
  const o = await punch(d, d === 23 ? '14:00' : '17:00', 'clock_out');
  log(`${d} Nov in 08:00 ${i.status} out ${d === 23 ? '14:00' : '17:00'} ${o.status}`);
}
