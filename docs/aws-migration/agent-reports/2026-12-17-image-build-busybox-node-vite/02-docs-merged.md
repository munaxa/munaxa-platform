# Addendum 02: Docs fixed and merged (18 Dec 2026)

munaxa-docs#202 **MERGED 00a3a03** (all 24 checks green): Node 22.24.0 base (`node:22-alpine3.24`), vite 7.3.8,
and the development antivirus image (`infra/antivirus`, Ubuntu noble) no longer carries `login` and `passwd`.

Why the antivirus change: Grype reports CVE-2026-150246 (HIGH) in Ubuntu's shadow 4.13+dfsg1-4ubuntu3.4
(`login`, `passwd`), and Ubuntu has no fixed build yet. Nothing in the image uses them at run time (the container
runs as clamav 101:102, never root, so nothing can log in, `su` or change accounts; the account exists from install).
They are purged with `dpkg --purge --force-depends --force-remove-essential` (adduser, install-time only, depends on
passwd), and the uid check is repeated. No `.grype.yaml` exception, so no owner sign-off needed. [R] When Ubuntu
ships a fixed shadow, the purge step can be removed. Suggested by the "Improve the Control website" thread, whose
docs#203 was waiting on this.

All five apps now build green. Nothing deployed; Testing off.
