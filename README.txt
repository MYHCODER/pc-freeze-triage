PC Freeze Triage v1.1 - Windows 10/11
=====================================

PURPOSE
This version addresses false storage-event classifications caused by informational events from unrelated providers. Event IDs are not globally unique. This tool checks the ACTUAL
provider plus severity to distinguish real storage errors from unrelated
informational events, and captures enough application crash details to
identify the faulty application when possible.

HOW TO USE
1. Extract this ZIP to a regular folder, not inside the compressed ZIP.
2. Double-click START-Triage-v1.1.cmd. No administrator prompt should appear.
3. When complete, open Reports and find PC-Freeze-Triage-<date>.zip.
4. Check it for filenames or personally identifying information and share only redacted excerpts if seeking support. No data is automatically transmitted.
5. If it fails, open Reports\Triage-...\Error.txt and review the error text for private data before sharing.

WHAT IT DOES
- READ ONLY: gathers Windows System warnings/errors from the last 7 days.
- Separates actual storage-related providers and WHEA hardware warnings.
- Reads application crash, hang, and Windows Error Reporting events.
- Requests physical disk statuses and optional reliability counters.
- Counts Chrome processes and installed extension folders.
- Writes JSON, text and ZIP reports locally.

LIMITATIONS
- Some counters may be missing or require elevated privileges.
- A healthy status does NOT prove an SSD is fault-free.
- This does not run DISM, SFC, CHKDSK, or any repairs.
- This tool has been structurally reviewed but not executed on Windows.
- Event messages may include file names, paths, application names, or private data.
  Review them before uploading.

OPTIONAL: CHROME ISOLATION TEST
Double-click START-Clean-Chrome-Test.cmd to open Chrome with a separate,
new, disposable test profile and without extensions. It does not alter your
existing profile or extensions. Browse as you normally would; if this copy
remains responsive while your usual one freezes, extensions or profile
configuration become more plausible causes. The test profile remains in
%%TEMP%%\PC-Freeze-Chrome-Isolation unless you later choose to delete it.

SAFETY
Do not run CHKDSK /F or /R, drive-cleanup scripts, firmware tools, system
restore, or registry cleaning because of a generic event count alone.
Back up important files before any potentially destructive storage repairs.

V1.1 CHANGELOG
- Replaced LevelDisplayName with numeric Level (1=Critical, 2=Error, 3=Warning).
- Event grouping now uses plain objects, never metadata-backed EventLogRecord display names.
- Missing provider message resources are handled per event; raw XML event data is used where available.
- Source filtering uses guarded provider access.
- Progress.txt records completed collection stages.
- The START-Triage.cmd alias also launches v1.1.

IMPORTANT: Event records can contain filenames, paths, or other sensitive strings.
Review Summary.txt and Report.json before sharing.
