# Addendum: installer in the Munaxa Work look (22 Dec 2026)

**Owner ask (Tamer, 06:48 and 06:50 UTC):** "Redesign these screens with munaxa work theme. Show me" and "Also use the work logo for exe icon and inside". Owner saw the real screenshots below and said **OK** (07:02 UTC).

**Built:** munaxa-work PR #190 (branch `claude/project-thread-2az9s9`).
- Maroon top band (#370B1F) with white titles and the white Munaxa M; maroon side picture with the white "munaxa work" logo and "Attendance Connector"; pale rose first/last screens (#FBF2F6).
- Arabic: "Open the settings page" is now افتح صفحة الإعدادات (the gap in the first report).
- Icons: setup file, `MunaxaAttendanceConnector.exe` and the uninstaller carry the Work logo; the program's Properties say Munaxa / Munaxa Attendance Connector / version (resedit 3.1.0, run after postject).
- Not changed: the service helper `MunaxaAttendanceConnectorService.exe` (WinSW, pinned by checksum) keeps its own icon.

Screenshots: real installs of the new setup file on a GitHub Windows Server 2025 runner (temporary workflow, since removed from the branch).

| | English | Arabic |
|---|---|---|
| Ready to install | ![](work-look/en-2-ready.png) | ![](work-look/ar-2-ready.png) |
| Installing | ![](work-look/en-3-installing.png) | ![](work-look/ar-3-installing.png) |
| Finished | ![](work-look/en-4-finished.png) | ![](work-look/ar-4-finished.png) |

Icons in Explorer: ![](work-look/5-icons.png)

Not deployed. The next pre-release from main (after the merge) is the installer customers download.
