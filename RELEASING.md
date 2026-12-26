# Windows release checklist

## Review before building

Follow [the security checklist](SECURITY.md) first. The tag workflow requires an exact match between the reviewed commit and the newly created tag. The owner controls pushes, tags, repository settings, integration approvals and publication. Leave the review variable unset while any check is pending.

## Windows verification

From the repository root on Windows, use Windows PowerShell 5.1 with .NET Framework 4.8, the .NET 10 SDK and WiX 3.14 already available via `WIX`. Run the same validation command as CI.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Validate.ps1
```

This creates unsigned test packages, checks both launch paths and extracts the MSI to compare its executable against the build. It leaves installed software alone. The test holds the shared instance guard to check duplicate launches, then starts each edition for one timer tick. An unavailable microphone is valid on a hosted runner.

The command writes `dist/validation.json` and returns a nonzero exit code on failed checks. CI retains this file as `windows-validation`. The report shows the commit, host OS, UTC start, mode, counts and details for each check. Use `-ReportPath` to keep multiple runs. Skipped checks are outstanding, even when the command exits successfully. Review any local paths in failure messages before sharing reports.

### Optional checks

- **Approved disposable account only.** Use `.\scripts\Validate.ps1 -IncludeMsiLifecycle` on a standard, non-elevated Windows account with no installed copy. It installs test version 0.0.1, upgrades to 0.0.2, checks that a downgrade fails for the expected reason and uninstalls the test product. It checks hashes, the Start menu target, registration and preservation of an unrelated file. On failure inspect the retained temporary directory and MSI logs before discarding the account. The test never runs in normal CI.
- **Release review.** On the reviewed master commit use `.\scripts\Validate.ps1 -CheckGitHub -Tag v1.2.3` with the proposed tag substituted. The [owner checks](SECURITY.md#owner-review-before-a-release) require an existing authorized GitHub CLI account. The test builds run only after the requested checks pass. To run the checks alone, invoke `.\scripts\Test-ReleaseVersion.ps1 -Tag v1.2.3` and `.\scripts\Review-Security.ps1` separately. The first command requires a dated entry in the changelog, with the new version first and every listed version strictly decreasing.
- **Signed Windows client.** Follow [the client checklist](tests/WINDOWS.md) with `-ReleaseDirectory`, `-Tag` and `-SignerThumbprint`. This mode skips local builds and checks downloaded packages without executing them. Confirm the actual CMD, portable EXE and installed shortcut interactively and record SmartScreen and microphone behavior.
- **Managed tests only.** With a freshly compiled test assembly containing manifest translations and the managed desktop assemblies loaded, pass `-AssemblyPath` to check C# analysis, simulated microphone transitions and both localization modes. This cannot certify Windows compatibility.

## Signing prerequisites

The workflow targets Windows SDK SignTool with a certificate in the signing identity's current-user Personal store. It supports an existing hardware-backed key through its Windows provider. The owner must approve the certificate, provider, timestamp authority and signing policy. Do not put a private key or PFX in this repository or a build artifact. The thumbprint selects a certificate. File and timestamp digests both use SHA-256.

Before enabling releases, the owner must protect version tags and the `signing` and `release` environments with required review and deployment restrictions. Set `SIGNING_THUMBPRINT` and `SIGNING_TIMESTAMP_URL` (HTTPS RFC 3161 endpoint) as variables in the signing environment. No signing service or certificate is supplied.

The signing job needs an isolated, single-use Windows runner labeled `self-hosted`, `windows`, `mic-indicator-signing` with the Windows prerequisites above and SignTool on PATH. Public repository jobs can target runner labels. Labels and environment names alone are **not access controls**. Keep the signer offline unless an approved job is independently restricted to the reviewed workflow, tag and commit. Require authorization for each key use, prevent pull-request access and discard the runner after use. If isolation cannot be enforced, leave signing disabled pending an approved hosted signing integration.

## Tag workflow

After owner review, a new tag such as `v1.2.3` triggers [release.yml](.github/workflows/release.yml). Use three decimal components without leading zeros. The maximum supported version is `255.255.65534`. Never reuse or move a release tag.

1. Validate the tag and `RELEASE_REVIEWED_SHA`, then run all CI checks on that commit.
2. After signing approval, rebuild from a clean checkout. Sign and timestamp the EXE. Verify the signature and signer, build the MSI around those exact bytes, sign and verify the MSI, then compare its extracted EXE with the signed original. Any failure stops the job.
3. Before approving publication, run the [Windows 10 and 11 checks](tests/WINDOWS.md) on the staged files. Record Defender and SmartScreen results, signatures, checksums and interactive microphone tests. Resolve any warnings first. The script ZIP remains a source distribution.
4. The separate publication job verifies the tag still points to the reviewed commit and checks the hashes. Only that job has contents write permission. It publishes the three versioned packages and `SHA256SUMS.txt` to the existing tag. Clear the review variable after use.

## Versioning and changelog

Use a stable three-part version for the script, portable executable and MSI together. Increase the major number for incompatible changes to launch, installation or supported Windows versions. Increase the minor number for compatible features and the patch number for compatible fixes, including security repairs. Reset lower components to zero when increasing a higher one. During initial 0.x development, use the next minor for breaking changes and call those changes out explicitly.

Keep user-visible changes in [CHANGELOG.md](CHANGELOG.md) under **Unreleased**. Before review, move them under a dated heading such as `## [1.2.3] - 2026-01-31`, leave an empty Unreleased section and include upgrade or rollback notes when needed. Check that the version is higher than every previous release and fits the tag limits above. The corresponding tag is `v1.2.3`, the MSI version is `1.2.3`, and the executable file version is `1.2.3.0`. The test version used by CI does not reserve a release number. Both ZIPs include the changelog.

## Withdrawing a faulty release

1. The owner pauses publication, cancels pending release jobs and clears `RELEASE_REVIEWED_SHA`. Record the tag, commit, package hashes and affected versions. If signatures or build integrity are in doubt, follow the [signing incident procedure](SECURITY.md#suspected-signing-key-compromise) first.
2. Warn users through the release page or an advisory. Identify the affected packages and the last independently verified safe version. Preserve evidence and the original tag. Never replace files under an existing version.
3. For the script or portable edition, exit the indicator, extract the verified previous package into a clean directory and launch that copy. Avoid mixing files across versions. For the MSI, prefer a higher-version corrective release. When a downgrade is essential, exit the app and remove the faulty version through Installed apps before installing a verified earlier MSI. Do not run a suspect installer or uninstaller during a signing incident. Follow incident response guidance instead.
4. Restore the last good behavior with a reviewed change on the release branch, assign a higher version, and repeat security review, signing and the complete Windows checks. Verify upgrade from the affected MSI and a clean install. Update the notice with the replacement version and checksums.
