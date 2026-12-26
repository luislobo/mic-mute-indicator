# To do

Checked items have a local implementation or a documented decision. Windows and hosted verification are tracked separately.

## Early work

- [x] Replace the proposed actionlint download with a project-owned Actions-aware [checker](scripts/check_workflows.py). See [coverage and limits](SECURITY.md).
- [ ] Confirm repository security before any release build. CodeQL for C# and Actions and a local credential check are implemented. Verify the hosted runs, enable native secret scanning with owner approval, and recheck Dependabot alerts.
- [x] Evaluate [gh-secure](https://github.com/GitHubSecurityLab/gh-secure). Keep manual review and advanced CodeQL setup. See [security checks](SECURITY.md).
- [x] Evaluate [Socket](https://socket.dev/). Defer integration until the dependency footprint warrants it.
- [x] Investigate code signing for the executable and installer. See [release requirements](RELEASING.md).

## Release sequence

- [x] Add a precompiled Windows executable alongside the script version.
- [x] Embed all translations in the executable and preserve the script resources.
- [ ] Run Windows CI for both editions and verify real microphone switches, disconnection, reconnection and sleep/resume on a desktop.
- [x] Add a per-user MSI with a Start menu shortcut.
- [ ] Verify first install, upgrade and uninstall on Windows.
- [x] Integrate executable signing, installer construction, installer signing and payload verification in that order.
- [x] Automate version-tagged GitHub releases with script ZIP, portable ZIP, MSI and SHA-256 checksums.
- [ ] Approve and provision signing and release protections. Verify a signed release end to end.

## Reliability and release checks

- [x] Prevent duplicate tray icons across both editions in one Windows session.
- [x] Detect a change of default microphone by endpoint ID, even when its name and mute state match. Notify in the user's UI language.
- [x] Add [simulated microphone tests](tests/Test-Microphone.ps1) for disconnect, reconnect, audio recovery and changes during sleep.
- [ ] Complete the [Windows 10 and 11 compatibility matrix](tests/WINDOWS.md) for both editions and the installed shortcut.
- [ ] Verify Microsoft Defender scans and SmartScreen download and launch behavior on the signed packages. Record results per client OS.
- [x] Ship a [changelog](CHANGELOG.md) and establish a [versioning policy](RELEASING.md#versioning-and-changelog).
- [x] Document [release rollback](RELEASING.md#withdrawing-a-faulty-release) and [signing key incident response](SECURITY.md#suspected-signing-key-compromise).

## Validation automation

- [x] Consolidate Windows build checks and save a JSON report of passed, failed and skipped checks.
- [x] Automate MSI install, upgrade, downgrade rejection and removal behind explicit approval. Actual Windows execution remains pending above.
- [x] Verify changelog versions and add read-only GitHub checks for the reviewed commit, CI, CodeQL, alerts and release protections.
- [x] Expand the microphone regression suite to 34 readings and document the owner configuration steps.

## Early-work status

The earlier CI and actionlint drafts passed the upstream playground. Execution of the pushed actionlint v1.7.12 workflow was unverified when it was superseded. The replacement runs locally without downloading a checker. Its GitHub run remains unverified.

At the last owner review, Dependabot alerts were enabled, code scanning needed setup and secret scanning alerts were disabled. No repository settings have been changed. A successful local check cannot establish the hosted status.

[Socket language support](https://docs.socket.dev/docs/language-support) covers NuGet. The lint project has no explicit NuGet packages. At review time Actions support was experimental and enterprise-only, and the [app permissions](https://docs.socket.dev/docs/permissions) included write access to contents and pull requests. No integration was granted.

[SignPath Foundation](https://signpath.org/terms.html) may offer free OSS signing, subject to eligibility and manual approval for every release. Its draft conditions require a released form, MFA, a published signing policy and verifiable builds. Confirm whether the current source-only distribution qualifies before applying. No application, agreement or credential has been created.
