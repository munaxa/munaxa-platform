# Connector: competitor look and code protection

23 December 2026. Thread "Test the fingerprint connector with 100 employees" (continued).

## What the owner asked

The owner uploaded a competitor's attendance connector (Menaitech "MenaTA") to compare, asked which is better and whether ours can resync a month of punches, then asked to protect our connector's code so it can't be read the way theirs could, and whether a free code-signing certificate is possible.

## The competitor connector, read without running it

The installer was unpacked and read statically (never executed). It is a Node.js app: a settings website and a small local API, installed as two Windows services. Sources: SQL Server, Postgres, MySQL and Oracle through a database view, plus BioTime/ZKTeco, BioStar2, Matrix COSEC and Keytech read directly from the device system. The view needs five columns (CardID, TransactionDate, TransactionType, LocationCode, LocationName). It remembers what it already sent in a local file and sends in batches; its "Resend All Data" button sends the whole table again.

Two weaknesses were noted (for comparison only, nothing copied):

- It turns off the TLS certificate check when uploading punches to its server, so the upload is not protected against a man-in-the-middle.
- It stores the database password in clear text in a config file next to the program.

Its code shipped as loose, readable JavaScript inside the installer, so its logic could be read with no effort.

## How ours compares

- Ours is safer on resync: it sends only new punches and skips what Munaxa Work already has, and a month-back resync is supported directly with the From/To dates on the Sync page ("Send old punches once"). Munaxa Work accepts punches up to 62 days old. Theirs re-sends the entire history each time.
- Ours keeps every punch and lets Work pair them, can ignore unknown device numbers, keeps TLS verification on, and shows each punch's site name.
- Theirs is ahead on breadth of device brands (COSEC, Keytech) and on in-app help pages and dashboard counters. Those were offered to the owner as ideas for later; none approved.

## The code protection shipped (munaxa-work#199, merged)

Our connector already travelled as a single bundle inside the `.exe`, but in readable form. The build now:

- **Minifies** the bundle (comments gone, names shortened; 4.47 MB to 2.38 MB).
- **Obfuscates** it (mangled names, base64-encoded string array), so what ships is unreadable, not our source. The heavy transforms (control-flow flattening, dead-code injection) are left off on purpose: on a bundle this size they multiply the file and slow startup for little gain, and are the ones most likely to break a dependency.
- **Embeds the V8 code cache** in the single-executable build, so the `.exe` also carries the compiled (bytecode) form.

Verified: the program still starts, the settings page still serves, 32/32 connector tests pass, and no readable internal symbols remain in the bundle. CI built the Windows installer and smoke-tested the obfuscated `.exe`.

Honest limits, told to the owner: this makes the code very hard to read but not truly impossible for a determined person; and the `.exe` is still not code-signed, so Windows shows "Unknown publisher" once at install.

## Code signing certificate

There is no truly free certificate that removes the Windows "Unknown publisher" warning for a closed commercial product. Free options (SignPath Foundation, Certum open-source) require the connector's code to be public on GitHub, which we will not do. A self-signed certificate is free but needs the customer to trust it on every machine, so it helps almost nothing. Free TLS certificates (Let's Encrypt) cannot sign a Windows program. The cheapest real certificate for a private product starts around 200 USD a year and now needs a hardware token or cloud signing service. The owner chose to ship without a certificate and accept the one-time install warning.

## Note

Real-site punch counts only; no real people's punch times are kept in this repository.
