import { appendFileSync } from 'node:fs';
const tok = {};
async function token(sub) {
  return await (await fetch(`http://127.0.0.1:3998/?sub=${sub}`)).text();
}
export async function clock(at) {
  const t = await (await fetch(`http://127.0.0.1:3998/?at=${encodeURIComponent(at)}`)).text();
  appendFileSync('/tmp/scn/calls.log', `--- clock set to ${t}\n`);
  return t;
}
export async function call(sub, method, path, body) {
  const r = await fetch(`http://127.0.0.1:3999/api/v1${path}`, {
    method,
    headers: { authorization: `Bearer ${await token(sub)}`, 'content-type': 'application/json' },
    body:
      body === undefined
        ? undefined
        : JSON.stringify(body, (k, v) => (typeof v === 'bigint' ? v.toString() : v)),
  });
  const text = await r.text();
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    json = text;
  }
  appendFileSync('/tmp/scn/calls.log', `${sub} ${method} ${path} -> ${r.status}\n`);
  return { status: r.status, body: json };
}
export const show = (x) => console.log(JSON.stringify(x, null, 1).slice(0, 4000));
