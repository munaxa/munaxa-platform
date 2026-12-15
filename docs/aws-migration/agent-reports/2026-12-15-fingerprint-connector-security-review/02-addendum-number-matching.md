# Addendum: device numbers as the table holds them (15 Dec 2026)

Owner, 15 Dec: "It should send employee number as it in the table, some companies have (xxx222, 222, xxxx22)".
munaxa-work#170 commits `a2bb451`, `576f79b`, `db1728c`, and the fix `166c5c6`.

## What changed
- The connector sends the device user number exactly as stored. Letters are allowed, up to 32 characters of `[A-Za-z0-9._/-]`, with no spaces or control characters. This is checked in the connector, in the Work DTO and by DB check constraints.
- Work matches in this order: an own device number (case ignored), then the same employee number (case ignored), then the same digits with leading zeros ignored.

## Checked [V]
1. A digits match that fits more than one current employee matches nobody. The reading goes to HR's unmatched list, so it never guesses.
2. An exact number wins over a digits match.
3. An own number cannot be set when it equals another person's own number, or another current employee's exact or digits form.
4. The digits fallback only fits current employees. An exact number still finds a leaver, so their old punches land on the right person.
5. The format is bounded, and all values are SQL parameters.

## Findings
| ID | Sev | Finding | Status |
|---|---|---|---|
| N-1 | Medium | The digits fallback ignored letters. Device user `yyy222` (another branch, or someone not yet in Work) landed on the only current `xxx222`, and `A1-22` matched `A12-2`. One person's punches would go to another person's attendance and pay. | **Fixed `166c5c6`:** digits are compared only when at least one of the two numbers has no letters, in SQL and in `pickMatch`. Specs: yyy222/xxx222 unmatched, A1-22/A12-2 unmatched, 222/xxx222 match, xxx222/222 match, 0042/EMP-42 match. |
| N-2 | Low | Own numbers were matched ignoring case, but the unique index was case-sensitive, so `a1` and `A1` could belong to two people. | **Fixed `166c5c6`:** the unique index is now on `(tenant_id, upper(device_number))`, edited in the unreleased migration. |

Status after this addendum: **0 open Critical/High/Medium. L-4 is the only open Low, an owner residual.**
