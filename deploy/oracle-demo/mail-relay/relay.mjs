// Stands in for Resend on the demo server: accepts Resend's `POST /emails` and hands the message to
// Mailpit, which keeps it for the password-protected mail page. Nothing leaves the server.
//
// Every product already sends through Resend's API; on the demo network "api.resend.com" resolves to
// the front door, which serves it here with the demo's own certificate. The bearer key must be the
// demo's MAIL_CAPTURE_KEY, so only the demo's own products can post. Node built-ins only.
import { createServer } from 'node:http';
import { randomUUID } from 'node:crypto';

const KEY = process.env.MAIL_CAPTURE_KEY ?? '';
const MAILPIT = process.env.MAILPIT_URL ?? 'http://mailpit:8025';
const MAX_BYTES = 5 * 1024 * 1024;

if (KEY.length < 16) {
  console.error('mail-relay: MAIL_CAPTURE_KEY is not set');
  process.exit(2);
}

const list = (v) => (v === undefined || v === null ? [] : Array.isArray(v) ? v : [v]);
// "Name <a@b>" or "a@b" -> { Email, Name }
const address = (raw) => {
  const text = String(raw).trim();
  const m = /^(.*)<([^>]+)>$/.exec(text);
  return m ? { Name: m[1].trim().replace(/^"|"$/g, ''), Email: m[2].trim() } : { Email: text };
};

const reply = (res, status, body) => {
  res.writeHead(status, { 'content-type': 'application/json' });
  res.end(JSON.stringify(body));
};

createServer((req, res) => {
  if (req.method !== 'POST' || req.url !== '/emails')
    return reply(res, 404, { message: 'Not found' });
  if (req.headers.authorization !== `Bearer ${KEY}`) {
    return reply(res, 401, { message: 'Invalid API key' });
  }
  const chunks = [];
  let size = 0;
  req.on('data', (c) => {
    size += c.length;
    if (size > MAX_BYTES) req.destroy();
    else chunks.push(c);
  });
  req.on('end', async () => {
    let mail;
    try {
      mail = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    } catch {
      return reply(res, 422, { message: 'Invalid JSON' });
    }
    const message = {
      From: address(mail.from ?? 'no-reply@mail.munaxa.com'),
      To: list(mail.to).map(address),
      Cc: list(mail.cc).map(address),
      Bcc: list(mail.bcc).map((a) => address(a).Email),
      ReplyTo: list(mail.reply_to).map(address),
      Subject: String(mail.subject ?? ''),
      Text: mail.text ?? '',
      HTML: mail.html ?? '',
      Tags: ['demo'],
    };
    try {
      const r = await fetch(`${MAILPIT}/api/v1/send`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(message),
        signal: AbortSignal.timeout(10_000),
      });
      if (!r.ok) return reply(res, 502, { message: `capture refused (${r.status})` });
      return reply(res, 200, { id: randomUUID() });
    } catch {
      return reply(res, 502, { message: 'capture unavailable' });
    }
  });
}).listen(8080, '0.0.0.0', () => console.log('mail-relay: listening on 8080'));
