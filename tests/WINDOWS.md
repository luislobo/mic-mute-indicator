# Windows release checks

Use a clean standard-user account on a maintained Windows 10 client and a Windows 11 client. Use an approved Windows 10 test image with current security updates. The hosted Windows Server job cannot confirm desktop compatibility. Repeat these checks for the exact signed candidate. Record the tag, commit, OS edition and build, architecture, package hashes, date and observed results. Mark skipped or blocked checks explicitly.

## Package and protection checks

1. From the approved staging location, use the normal browser download path. Keep the original download metadata. Use a dedicated directory containing the script ZIP, portable ZIP, MSI and `SHA256SUMS.txt`. If staging delivers an outer ZIP, extract it with Explorer. Compare the manifest with the one reviewed by the release owner. A checksum from the same download alone cannot establish authenticity.
2. Use a trusted checkout of the reviewed commit and Windows PowerShell 5.1. Supply the actual version and the expected certificate thumbprint obtained independently from the owner.

   ```powershell
   .\scripts\Validate.ps1 -ReleaseDirectory $folder -Tag $tag -SignerThumbprint $thumbprint -ReportPath ".\dist\client-$tag.json"
   ```

   The script checks all three hashes, verifies the MSI and portable EXE signatures and timestamps, checks the EXE file version and requests Microsoft Defender custom scans of the folder and extracted EXE. It launches no package. Record Defender's definition version and confirm the scans completed in Windows Security or the Defender operational log. Review any detections during the scan. If Defender is unavailable, access is denied or the script fails, stop and record the blocker.
3. Confirm SmartScreen is active under **Windows Security → App & browser control → Reputation-based protection**. Record any browser warnings. Use Explorer to extract the original ZIP files and check the downloaded launchers and MSI for Internet origin metadata with `Get-Content -LiteralPath $path -Stream Zone.Identifier`. Record the zone, without sharing private download URLs. If the Internet zone marker is absent, SmartScreen behavior is unverified. The temporary EXE extracted by the script is for scanning only.
4. Launch each original edition from Explorer in turn. Record any SmartScreen prompt, publisher and decision separately for the CMD, EXE and MSI. Stop on warnings, unexpected publishers or blocks. Keep protections and file metadata intact. A valid signature does not guarantee SmartScreen reputation. If the public download path differs from staging, repeat the download checks after the owner publishes.

## Microphone and installation checks

Test the script and portable EXE separately with two identifiable recording endpoints. Leave several seconds between actions. Use the Windows **default recording device** and endpoint mute control. Application-specific mute and the separate communications default can differ.

| Action | Expected result |
| --- | --- |
| Start the first edition, then start it again and launch the other edition | One tray icon. After Exit the other edition can start. |
| Toggle endpoint mute and hover over the icon | Red when muted, green when unmuted. The tooltip and menu show the new state and device. |
| Connect a second input without switching the default | The indicator continues following the original microphone. |
| Make the second input the default, then change mute on each device separately | The tray follows only the new default. With notifications allowed, one switch notification shows its name and state. |
| Switch between two inputs with identical names and mute states, if available | One switch notification. Subsequent mute changes follow the new endpoint. |
| Disconnect the active input while another is available | The tray follows whichever device Windows selects next. |
| Disconnect all inputs, then reconnect the last one | Gray question mark while unavailable. The current name and state return without restarting or a false switch alert. |
| Sleep and wake with the same input, then repeat with the active USB input disconnected during sleep | After Windows audio recovers, the tray shows the current default and mute state or gray if none is available. No second icon. |
| Open Sound settings, check the localized menu, then Exit | Settings opens and the tray icon disappears on exit. |

The optional automated MSI test uses unsigned test builds on a separate disposable account. For signed candidates, with installation approval, check first install, Start menu launch, upgrade, downgrade rejection and removal as described in [the release checklist](../RELEASING.md). Repeat the device switch check from the installed shortcut.

## Record per candidate

| Check | Windows 10 | Windows 11 |
| --- | --- | --- |
| OS build, architecture, tag and commit | Pending | Pending |
| Hashes, signatures, version and Defender scan | Pending | Pending |
| SmartScreen download and launch observations | Pending | Pending |
| Script microphone, resume and duplicate launch checks | Pending | Pending |
| Portable microphone, resume and duplicate launch checks | Pending | Pending |
| MSI lifecycle and installed shortcut | Pending | Pending |
