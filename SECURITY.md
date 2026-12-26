# Security checks

Run these commands from the repository root with Python 3 and the system PyYAML package. CI uses the Ubuntu runner's system Python. Missing tools fail the job. No checker binaries or validation rules are fetched.

    /usr/bin/python3 -B -m unittest discover -s tests -v
    /usr/bin/python3 -B scripts/check_workflows.py
    /usr/bin/python3 -B scripts/check_secrets.py

The project-owned workflow checker recognizes the subset used here. It checks YAML and duplicate keys, selected triggers, runners, explicit permissions, job dependencies and cycles, step shape, full commit pins for allowed GitHub actions, and direct expression interpolation in shell scripts. It rejects unsupported keys and aliases. Update its allowlist and tests together when adding Actions features. It cannot resolve commits, verify the runner image, validate action inputs, interpret expressions or shell code, or reproduce GitHub's event and permission rules. Confirm the actual CI runs.

The local credential check flags common private key files and headers, GitHub token patterns and AWS access key IDs in tracked files without logging matching lines. It misses other formats and history. Keep GitHub secret scanning and Dependabot alerts enabled. Review every alert and revoke exposed credentials immediately. Never submit a real secret in a test or issue.

CI runs GitHub CodeQL for C# and Actions on changes and weekly. Findings or missing reports block packaging. Review PowerShell and installer changes manually. The checkout and CodeQL actions are pinned. Review upstream releases before updating any pin.

## Owner review before a release

Use an existing account with the appropriate repository permissions. Make only approved changes. If a control is unavailable or enforced by an organization, record the limitation and keep release authorization unset.

1. **Repository → Settings → Code security** (also called **Advanced Security**). Confirm the dependency graph and Dependabot alerts are enabled. With approval, enable secret scanning alerts. Review push protection separately. Under **Security**, review open Dependabot, secret scanning and code scanning alerts and address each finding.
2. **Actions → CI**. After pushing the reviewed changes to master, open the run for the exact commit. Verify the workflow checker, both CodeQL jobs and Windows checks. Under **Security → Code scanning**, confirm current results for C# and Actions. This repository uses an advanced CodeQL workflow. Avoid enabling the overlapping default setup. If Actions is restricted, review the existing allowlist for the pinned GitHub actions before proposing any changes.
3. **Settings → Rules → Rulesets**. With approval, add or review an active tag ruleset for `v*`. Restrict creation to trusted release maintainers and prevent unauthorized updates and deletions. Review bypass actors and protection for master, including workflow changes. Keep the signer isolated as described in [signing prerequisites](RELEASING.md#signing-prerequisites). The script cannot establish who can bypass rules or reach a signing key.
4. **Settings → Environments**. Review the `signing` and `release` environments separately. Configure required reviewers and, where supported, prevent self-review and administrator bypass. Under **Deployment branches and tags** select **Selected branches and tags**. Add a **Tag** rule for `v*` and remove unrelated deployment rules only with approval. In `signing`, add environment variables `SIGNING_THUMBPRINT` and `SIGNING_TIMESTAMP_URL` only after confirming the certificate and HTTPS timestamp service. Never enter a private key in either variable.
5. From a clean checkout matching remote master, run `./scripts/Review-Security.ps1`. It uses Git and read-only GitHub CLI requests. It checks the latest push run, CodeQL results, alerts, required reviewers, tag filters and presence of the two signing variable names. Missing access, stale analyses, open alerts and failed checks block review. It does not validate certificate trust, individual reviewer identities, provider permissions or the effectiveness of tag protections. Do not add an administrator token to Actions.
6. **Settings → Secrets and variables → Actions → Variables**. After the checks and manual review, authorize only the intended commit by setting the repository variable `RELEASE_REVIEWED_SHA` to its full 40-character SHA. This is a manual attestation. Keep it unset while review is pending. Clear it after use or if anything changes, and cancel any pending release if authorization is withdrawn. The owner controls the tag push and both release approvals.

[gh-secure](https://github.com/GitHubSecurityLab/gh-secure) can assess and modify multiple repository settings with elevated access. Its secret scanning option enables push protection and requires base scanning to be enabled separately. Its CodeQL default setup overlaps with this advanced workflow. Use manual review here. No extension, broad settings changes or additional integration are required.

## Suspected signing key compromise

1. Stop signing and publication immediately. Notify the owner and certificate provider through trusted private channels. The owner should cancel pending jobs, clear the reviewed SHA, isolate the signer and suspend key access at the provider. A workflow variable change alone cannot stop a running signing operation.
2. Preserve runner and provider audit logs, workflow IDs, source commits, certificate serial numbers, timestamps, hashes and affected artifacts in restricted storage. Do not copy private keys or include credentials in a report. Establish the earliest possible exposure and inventory everything signed since then.
3. Coordinate revocation with the issuing certificate authority immediately. Have the owner revoke related compromised access, review repository and environment permissions, and investigate unauthorized releases. Publish an advisory identifying suspect versions and hashes, including instructions to stop running affected files. A valid timestamp alone cannot establish that a build is safe.
4. With explicit approval, provision a new key and certificate on a clean, isolated signer. Verify the replacement identity through a separate trusted channel. Review all changes and build inputs since the last trusted commit, then rebuild from trusted source under a new version. Never re-sign a suspect binary.
5. Before resuming, verify the new signer and timestamps, review provider logs, repeat [Windows client checks](tests/WINDOWS.md) and confirm release protections. Update the advisory with verified replacement hashes, the new certificate identity and recovery steps. Record the cause and preventive changes.
