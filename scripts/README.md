# Example AD baseline script

`setup-ad.ps1` is an example baseline script — OU structure, security groups, password policy, DNS settings — written as a reference for the kind of post-promotion configuration a new domain typically needs. It's domain-agnostic: it reads the domain's actual name and distinguished name at runtime via `Get-ADDomain`, so you can point it at any domain without editing the script itself.

## Status: untested baseline

- This script was not run against DC01 or any other system while building this guide.
- Do not run it against a live system without reviewing it yourself first, and test it against a disposable OU or a throwaway lab domain before using it anywhere that matters.
- It prompts interactively for the example account passwords and never stores a password in the file.
- The `if (-not (Get-AD...))` guards throughout are intended to make repeat runs safe, but that idempotency was never verified against a real domain.

## What it does, if run

1. Creates a `LAB` OU structure (`Admins`, `Users`, `Computers`, `Servers`, `Groups`, `Service Accounts`, `Disabled`) — a flat, single-site layout meant as a generic starting point, not a specific organisation's structure.
2. Creates an example security group (`SG-IT-Admins`) and nests it into `Domain Admins`.
3. Moves an existing `itadmin` account into `LAB\Admins` and adds it to `SG-IT-Admins`, if that account exists.
4. Creates a couple of example test accounts, each required to change its password at first logon.
5. Redirects default computer/user object creation to the `LAB\Computers` and `LAB\Users` containers.
6. Sets a domain password and lockout policy (12-character minimum, complexity on, 24-entry history, 180-day max age, 5 attempts / 15-minute lockout) — a reasonable baseline for a teaching lab, not a specific compliance requirement.
7. Enables the AD Recycle Bin.
8. Creates a reverse DNS lookup zone, sets generic public DNS forwarders, and enables 7-day scavenging.
9. Configures the PDC emulator to sync time from public NTP pools.
10. Prints a summary of the OUs and users it created or found.

## Running it

On the domain controller, in an elevated PowerShell prompt:

```powershell
.\setup-ad.ps1
```

Read through the script first — it's short enough to review in a few minutes — and adjust the OU names, group names, and policy values to match what you actually want to teach or test.
