# Cloudflare in front of the ALB (`cloudflare_front`, OPTIONAL)

**Status: built, off.** Terraform variable `cloudflare_front` (default `false`) in
[stack/edge.tf](stack/edge.tf). Nothing in Cloudflare has been changed. Turning it on is an owner
action, in the order below. It follows the owner's pick of item 1 in the 13-14 Dec speed and
security audit (agent-reports `2026-12-13-work-speed-and-access-security`, finding S-1: no shield
in front of the ALB, and P-1: no cache).

The 21 Nov decision still holds: AWS is the hosting platform and Cloudflare is never required to
deploy or run Munaxa. With the switch off, everything works exactly as before.

## What it does

| Switch                       | Off (default)                     | On                                                                |
| ---------------------------- | --------------------------------- | ----------------------------------------------------------------- |
| Who can reach the ALB        | the whole internet (`0.0.0.0/0`)  | Cloudflare's 15 IPv4 ranges, plus `operator_cidrs`                |
| `TRUST_PROXY_HOPS` (apps)    | `1` (the ALB)                     | `2` (Cloudflare, then the ALB): Identity, Control API, Work API   |
| Cloudflare records           | DNS only (grey cloud)             | proxied (orange cloud), except the operator host                  |

With it on, nobody can go around Cloudflare to the ALB, Cloudflare's free shield (DDoS, managed
rules, bot checks) sees every request, and it caches the sites' static files (`/_next/static/*`)
close to the visitor.

The operator host (`operator-test.munaxa.com`) stays **DNS only**: its ALB rules (30, 31) check the
visitor's own address against `operator_cidrs`, which a proxied record would hide. Its ranges stay
open at the ALB for that reason.

## Before you start: the certificate (Testing only)

Cloudflare's free certificate covers `munaxa.com` and one level below it (`work.munaxa.com`). The
Testing names are two levels down (`work.test.munaxa.com`), which the free certificate does **not**
cover: proxied, they would show a certificate error. For Testing there are two choices:

1. Cloudflare **Advanced Certificate Manager** (about USD 10 a month) with a certificate for
   `*.test.munaxa.com`; or
2. leave Testing DNS only and turn the switch on for Production only, whose names
   (`work.munaxa.com`, `id.munaxa.com`) the free certificate covers.

## Turning it on (one session, in this order)

1. **Cloudflare, SSL/TLS > Overview:** encryption mode **Full (strict)**. The ALB already has a
   valid AWS certificate for every host; anything weaker lets Cloudflare talk to it unchecked.
2. **Cloudflare, Security > Bots:** leave **Bot Fight Mode off**. The phone app and the services
   call these hosts without a browser, and Bot Fight Mode would challenge them. Use the managed
   rules and rate limiting instead (step 6).
3. **GitHub, munaxa-platform:** set `cloudflare_front = true` in `infra/aws/stack/envs/<env>.tfvars`
   and its apply intent (`envs/<env>.expected-changes.json`): the ALB's two ingress rules replaced
   by 2 per range, and the Identity, Control API and Work API task definitions replaced. Merge, then
   run the reviewed apply (`aws-terraform.yml`, Approve).
4. **Cloudflare, DNS:** in the **same few minutes** as the apply, switch the public hosts to
   **Proxied** (orange cloud): `id`, `control-api`, `work`, `school`, `docs` under `test`. Leave
   `operator-test` and the four `testing-edge` NS records as they are. Between the apply and this
   step, visitors are refused; the other order lets visitors share Cloudflare's address in the
   limits for a few minutes, which is the smaller harm.
5. **Check:** the site opens, the app signs in, and a response has a `cf-ray` header.
6. **Cloudflare, Security > WAF:** turn on the free **Cloudflare Managed Free Ruleset**, and add one
   rate limiting rule on `/api/auth/*` (for example 20 requests per 10 seconds per IP, block for 10
   seconds), as an outer layer on top of the apps' own limits.

## Turning it off

Switch the records back to **DNS only** first, then set `cloudflare_front = false` and apply. The
ALB gets back exactly its two internet rules, under their old names.

## Keeping the ranges current

`cloudflare_ipv4_ranges` holds Cloudflare's published list (https://www.cloudflare.com/ips/, last
changed 28 Sep 2023, checked 14 Dec 2026). Cloudflare announces changes in advance; when it
changes, update the variable and apply.

## Limits to know

- **Any Cloudflare customer can reach the ALB** (review 14 Dec, L-3). The ranges prove the
  connection comes from Cloudflare, not from Munaxa's own zone: someone could point their own
  Cloudflare site at the ALB and skip Munaxa's WAF rules (the apps' own checks and limits still
  apply). The next step, when wanted: a Cloudflare Transform Rule that adds a secret header to
  every request, and ALB rules that answer 403 without it (or ALB mutual TLS with Cloudflare's
  Authenticated Origin Pulls certificate). Not built; it needs its own Terraform change.
- **Operator ranges are trusted with the visitor address** (review 14 Dec, L-2). With the switch
  on, the apps count two proxies, and a request from an operator range goes straight to the ALB,
  so its sender could choose the address the apps see (`X-Forwarded-For`), for example in the sign-in
  limiter and the logs. Only the operator's own ranges can do this. Leave `operator_cidrs` empty, or
  proxy the operator host through Cloudflare Access too, if that is not acceptable.

- Cloudflare waits up to 100 seconds for a response on the free plan. A Docs preview stream that
  keeps sending data is fine; one silent for 100 seconds is cut.
- Uploads are limited to 100 MB per request on the free plan (Munaxa's own limits are lower).
- The ALB is reached from Cloudflare's addresses only, so the live probe recipe (an ECS task calling
  the public host names) still works: its calls go through Cloudflare like anyone else's.
