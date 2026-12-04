# PC Freeze Triage

[![Source checks](https://github.com/MYHCODER/pc-freeze-triage/actions/workflows/checks.yml/badge.svg?branch=main)](https://github.com/MYHCODER/pc-freeze-triage/actions/workflows/checks.yml) · [Releases](https://github.com/MYHCODER/pc-freeze-triage/releases) · [MIT License](LICENSE)

A local Windows diagnostic utility that gathers evidence about freezes, crashes, hardware warnings and Chrome activity. It does not repair Windows or send reports anywhere.

## Usage

1. Download or clone the source and extract it into a writable folder.
2. On Windows 10/11, inspect `Focused-Triage.ps1`, then run `START-Triage.cmd` or execute the script with Windows PowerShell 5.1.
3. Open the generated `Reports` folder and review `Summary.txt` and `Report.json` in the report ZIP. Share only redacted excerpts if asking for help.

The launcher uses a process-scoped PowerShell execution-policy bypass; inspect the source before running it. No elevation is requested. Optional Chrome isolation launches a separate local profile with extensions disabled; this creates a profile in the Windows temporary directory and opens Google in Chrome.

## Scope

- Last seven days of System and Application event logs (bounded queries).
- Storage-provider and WHEA warning/error counts, app crash/hang events.
- Physical-disk inventory and available reliability counters.
- Chrome process and extension-directory counts.

Missing data or zero errors cannot prove hardware health. No repair commands are run. Reports may include private paths or messages. Do not upload them to public issues.

See `README.txt` for the original v1.1 changelog and limitations. GitHub Actions checks syntax with Windows PowerShell. Runtime checks require Windows event logs, Chrome, and Windows storage cmdlets as applicable.

## Contributing and license

See the [contribution guide](CONTRIBUTING.md) for development and the [security policy](SECURITY.md) for private reporting.

Created by [MYHCODER](https://github.com/MYHCODER). Source and bundled assets are available under the [MIT License](LICENSE).
