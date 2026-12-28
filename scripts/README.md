# Proposed AD baseline script

I didn't copy `setup-ad.ps1` from a working source file — I rebuilt it from the guide's Appendix A. The guide itself says the script was packed into an ISO and attached to DC01's virtual DVD drive but **never actually run**; the lab ended before it got that far. There's no original `.ps1`, no transcript, no log (`C:\CORP-AD-setup.log`) to check it against.

## Why it's a rebuild, not a copy-paste

In the PDF, the script is laid out in two columns — code on the left, comments on the right — which reads fine on the page but turns into a mess when you pull text out of it, because the extraction just reads left to right across the whole page width, ignoring the columns. So a line that's meant to be:

```powershell
$domainDN = $domain.DistinguishedName   # DC=corp,DC=local
```

comes out as the code and the comment on two separate, misaligned lines. None of that is ambiguous once you know what the code is supposed to do, so I put it back together by hand below. Still — this is a careful rebuild, not a byte-for-byte copy of something that was actually tested.

## Status: untested baseline

- This script was not run against DC01 or any other system in this lab.
- I have not executed it here either. Do not run it against a live system without reviewing it yourself first, and test it against a disposable OU or a throwaway lab domain before using it anywhere that matters.
- It prompts interactively for the staff/test account password and never stores a password in the file — that behaviour is preserved in the reconstruction.
- Repeat execution (running it a second time against a domain it has already configured) is explicitly noted in the original as untested; the `if (-not (Get-AD... ))` guards throughout suggest it was written to be idempotent, but that was never verified.

## What it does, if run

1. Creates the `CORP` OU structure (`Admins`, `Users\SiteA`, `Users\SiteB`, `Computers`, `Servers`, `Groups`, `Service Accounts`, `Disabled`).
2. Creates security groups (`SG-IT-Admins`, `SG-Staff`, `SG-SiteA`, `SG-SiteB`, `SG-Web-Unrestricted`) and nests `SG-IT-Admins` into `Domain Admins`.
3. Moves an existing `itadmin` account into `CORP\Admins` and adds it to `SG-IT-Admins`, if that account exists.
4. Creates three example staff/test accounts (`it.user01`, `test.user1`, `test.user2`), each required to change its password at first logon.
5. Redirects default computer/user object creation to the `CORP\Computers` and `CORP\Users` containers.
6. Sets a domain password and lockout policy (12-character minimum, complexity on, 24-entry history, 180-day max age, 5 attempts / 15-minute lockout).
7. Enables the AD Recycle Bin.
8. Creates a reverse DNS lookup zone, sets DNS forwarders (`1.1.1.1`, `8.8.8.8`), and enables 7-day scavenging.
9. Configures the PDC emulator to sync time from `pool.ntp.org` / `time.windows.com`.
10. Prints a summary of the OUs and users it created or found.

Run target (per the guide): on DC01, in an elevated PowerShell prompt, as `d:\setup-ad.ps1` (the script ISO mounted as drive D:).
