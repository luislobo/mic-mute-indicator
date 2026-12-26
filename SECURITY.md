# Security checks

Run these commands from the repository root with Python 3 and the system PyYAML package. CI uses the Ubuntu runner's system Python. Missing tools fail the job. No checker binaries or validation rules are fetched.

    /usr/bin/python3 -B -m unittest discover -s tests -v
    /usr/bin/python3 -B scripts/check_workflows.py
    /usr/bin/python3 -B scripts/check_secrets.py

The project-owned workflow checker recognizes the subset used here. It checks YAML and duplicate keys, selected triggers, runners, explicit permissions, job dependencies and cycles, step shape, full commit pins for allowed GitHub actions, and direct expression interpolation in shell scripts. It rejects unsupported keys and aliases. Update its allowlist and tests together when adding Actions features. It cannot resolve commits, verify the runner image, validate action inputs, interpret expressions or shell code, or reproduce GitHub's event and permission rules. Confirm the actual CI runs.

The local credential check flags common private key files and headers, GitHub token patterns and AWS access key IDs in tracked files without logging matching lines. It misses other formats and history. Keep GitHub secret scanning and Dependabot alerts enabled. Review every alert and revoke exposed credentials immediately. Never submit a real secret in a test or issue.

CI runs GitHub CodeQL for C# and Actions on changes and weekly. Findings or missing reports block packaging. Review PowerShell and installer changes manually. The checkout and CodeQL actions are pinned. Review upstream releases before updating any pin.

## Owner review before a release

1. Confirm GitHub secret scanning alerts and Dependabot alerts are enabled. Review push protection separately. Use the advanced CodeQL workflow here and check that both analyses completed on the intended master commit.
2. From an already authorized maintainer account, run `./scripts/Review-Security.ps1`. It makes read-only GitHub CLI requests for alert status and the master commit. A failure or an unreadable result blocks review. Do not add an administrator token to Actions.
3. Inspect that commit, its checks and the security dashboards. Only after approval, set the repository variable `RELEASE_REVIEWED_SHA` to that exact full commit ID. Clear it after the release or if anything changes. This is a manual attestation. The workflow cannot monitor later changes to repository settings. Protect tags and restrict release approvals to trusted maintainers.

[gh-secure](https://github.com/GitHubSecurityLab/gh-secure) can assess and modify multiple repository settings with elevated access. Its secret scanning option enables push protection and requires base scanning to be enabled separately. Its CodeQL default setup overlaps with this advanced workflow. Use manual review here. No extension, broad settings changes or additional integration are required.
