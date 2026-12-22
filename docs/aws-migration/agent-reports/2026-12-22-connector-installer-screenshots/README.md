# Attendance Connector: Windows installer screenshots (22 Dec 2026)

**Owner ask (Tamer, 22 Dec 06:13 UTC):** show the install step of the Munaxa Attendance Connector, the Windows installer itself.

**Result:** real screenshots, not mockups. The published installer `MunaxaAttendanceConnectorSetup-1.0.12.exe`
(pre-release `attendance-connector-1.0.12`, built from munaxa-work main 8b741fa, the connector code on main is unchanged since)
was installed on a GitHub-hosted Windows Server 2025 computer and clicked through screen by screen, once in English and once in Arabic.
Temporary workflow `connector-installer-screenshots.yml` on branch `claude/project-thread-2az9s9` of munaxa-work, run 50988818357 (success). Nothing merged into the app, nothing deployed.

## The screens, in order

| Step | English | Arabic |
|---|---|---|
| 1. Choose the language (English or Arabic) | ![](en-1-language.png) | ![](ar-1b-language-arabic.png) |
| 2. Ready to install, press Install | ![](en-2-ready.png) | ![](ar-2-ready.png) |
| 3. Installing (also sets up the Windows service and locks the data folder) | ![](en-3-installing.png) | ![](ar-3-installing.png) |
| 4. Finished: "View README.txt" and "Open the settings page" ticked, press Finish | ![](en-4-finished.png) | ![](ar-4-finished.png) |

There is no folder page and no Start menu page: the installer always uses `C:\Program Files\Munaxa\Attendance Connector` (by design in `connector.iss`).
Windows asks an administrator to allow the change (UAC) before step 1 on a normal PC. On a customer PC Windows may first show
"Windows protected your PC" because the installer is not code-signed (owner decision 15 Dec): choose More info, then Run anyway.
Neither prompt appears on the cloud test computer, so they are not pictured.

After Finish the settings page `http://localhost:8765` opens in the browser (on the test computer Edge showed its own first-run screen instead).

## Findings

- After each install the service `MunaxaAttendanceConnector` was Running.
- **Small gap:** in Arabic the finish page still says "Open the settings page" in English (the text is fixed in `connector.iss` without an Arabic version). Not changed; a one-line fix if wanted.
- "Munaxa Attendance Connector" stays in Latin letters in the Arabic screens, as the brand rule requires.
