# To do

## Early work

- [ ] Add an Actions-aware workflow checker.
- [ ] Add security checks (code scanning, secret scanning, and dependency alerts); evaluate [gh-secure](https://github.com/GitHubSecurityLab/gh-secure).
- [ ] Evaluate [Socket](https://socket.dev/) for supply-chain scanning and add it if suitable and available for this open-source project.
- [ ] Investigate code signing for the executable and installer.

Put repository security measures in place before building release artifacts to help detect malicious changes early.

## Release sequence

- [ ] Build a precompiled Windows executable alongside the existing script version.
- [ ] Bundle localization resources and test both versions on Windows.
- [ ] Add a simple installer.
- [ ] Integrate executable and installer signing into the GitHub Actions release workflow.
- [ ] Package the executable and installer and automate version-tagged GitHub releases.

In the release workflow, sign the executable before building the installer, then sign the installer before release.


## Early-work status

Existing CI and the new actionlint workflow passed the official playground. The checksum-pinned actionlint v1.7.12 workflow is in `.github/workflows/actionlint.yml` locally with user approval; it has not yet been executed in CI.

Dependabot alerts are enabled. Code scanning needs setup and secret scanning alerts are disabled; no repository settings were changed.

Socket: NuGet support is generally available, but GitHub Actions support is experimental and requires enterprise access. The lint project has no explicit NuGet package references. Defer integration for now; revisit if dependencies warrant it. The GitHub app requests read/write access to contents and pull requests. See https://docs.socket.dev/docs/language-support and https://docs.socket.dev/docs/permissions.

Signing: SignPath Foundation is a possible free OSS option, subject to eligibility and manual approval for every release. Its draft conditions require a released form, MFA, a published signing policy, and verifiable builds. The source-only release may not satisfy the released-form requirement; confirm eligibility before applying. See https://signpath.org/terms.html.