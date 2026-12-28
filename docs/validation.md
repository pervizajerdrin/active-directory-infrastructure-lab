# Validation

Every test run against this lab, in the order it was performed. Evidence references point to the guide's captures (page numbers refer to [the PDF](guide/Active-Directory-Case-Study-and-Deployment-Guide.pdf)) or to files in [assets/](../assets/). Failed checks and their successful retests are kept as separate rows, not merged, so the record shows what actually happened.

| # | Test | Expected result | Actual result | Status | Evidence |
|---|---|---|---|---|---|
| 1 | POST / firmware check (F9 RBSU) | VT-x, VT-d, No-Execute Memory Protection enabled; two CPUs detected | 16 cores enabled with Hyper-Threading; two fault codes also reported (1615 power bay, iLO 4 self-test error) | Pass, with faults noted | Guide p.15–16; see [troubleshooting.md](troubleshooting.md) |
| 2 | ESXi installation | Installer completes on the HP logical volume | Completed in ~10 minutes; CPU future-support warning acknowledged | Pass | Guide p.17–19 |
| 3 | Datastore and media upload | VMFS6 datastore created; ISO uploaded | datastore1, 710.25 GB; Windows Server 2025 ISO (7.6 GB) uploaded in ~6 minutes | Pass | Guide p.20–21 |
| 4 | DC01 VM creation | VM created with planned spec | 4 vCPU, 32,768 MB RAM, 150 GB thin-provisioned disk, EFI firmware | Pass | Guide p.22–24 |
| 5 | Windows Server 2025 installation | Clean install completes | Completed; Desktop Experience, Standard Evaluation edition confirmed on the confirmation screen | Pass | Guide p.25–29 |
| 6 | AD DS role install via GUI wizard | Role installs | **Wizard stalled twice at server selection** | **Fail** | See [troubleshooting.md](troubleshooting.md) — client DNS cause |
| 6b | AD DS role install via PowerShell (retry) | `Install-WindowsFeature AD-Domain-Services -IncludeManagementTools` succeeds | `Success = True`, `Restart Needed = No`; AD DS, GPMC, AD DS/LDS tools, AD PowerShell module installed | Pass (retest) | Guide p.30–31 |
| 7 | Domain controller promotion | New forest `corp.local` created, DNS and Global Catalog operational | Promotion completed; directory partitions, DNS zones and SYSVOL created; DC01 restarted | Pass | Guide p.32–37 |
| 8 | Static IP configuration on DC01 | `192.168.1.11` applied after promotion | **First check returned APIPA address `169.254.212.58`** | **Fail** | [assets/ipconfig-apipa-before-fix.png](../assets/ipconfig-apipa-before-fix.png) |
| 8b | Static IP re-application (retest) | `192.168.1.11` applied | `ipconfig` confirmed `192.168.1.11` / `255.255.255.0` | Pass (retest) | [assets/ipconfig-static-after-fix.png](../assets/ipconfig-static-after-fix.png) |
| 9 | `ping 192.168.1.11` from the client | Reply | Replies in 1–2 ms | Pass | Guide p.38 |
| 10 | `nslookup corp.local 192.168.1.11` | Resolves to DC01 | `192.168.1.11` | Pass | Guide p.38 |
| 11 | `nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11` | Returns DC01's LDAP SRV record | `dc01.corp.local`, port 389 | Pass | Guide p.38 |
| 12 | `nltest /dsgetdc:corp.local` | Locates DC01 | `\\DC01`, `192.168.1.11` | Pass | Guide p.38 |
| 13 | Domain join (client, with DNS still on the router) | Join succeeds | **Could not complete / server selection issue** (see test 6) | Fail | [troubleshooting.md](troubleshooting.md) |
| 13b | Domain join (client, DNS set to DC01) | Join succeeds | `PartOfDomain = True` | Pass (retest) | Guide p.42 |
| 14 | Domain leave (client) | Returns to `WORKGROUP` | Back in `WORKGROUP`, local account sign-in confirmed | Pass | Guide p.42 |
| 15 | Client DNS reset to automatic after leaving the domain | DNS reverts to router / automatic | **Still pointed at `192.168.1.11` at the last recorded check** | **Open — not completed** | Guide p.42, p.47 |
| 16 | OU and account creation (`CORP`, `Admins`, `Users`, `itadmin`) | Structure created in ADUC | Created; `itadmin` not yet moved to `CORP\Admins` or confirmed in `SG-IT-Admins` (left to the baseline script) | Pass (partial — see [scripts/](../scripts/)) | Guide p.40 |
| 17 | Proposed AD baseline script (Appendix A) | Script applies the full baseline (groups, accounts, password policy, DNS, AD Recycle Bin) | **Never executed** — ISO attached to DC01's virtual DVD drive, script not run | **Untested** | Guide p.41, Appendix A |
| 18 | Hardware sensor check after the fan incident | Fans and PSUs report healthy | Fan block 5 "Degraded"; PSU 1 without input; all temperatures within normal range | Open hardware issue, host otherwise stable | See [troubleshooting.md](troubleshooting.md) |
| 19 | Replication, failover, backup recovery | Not run — single controller, single host | N/A | **Not tested** | Out of scope for this lab |
| 20 | 50-user performance / capacity | Not run — one client used throughout | N/A | **Not tested** | Out of scope for this lab |

## Reading this table

- A row marked **Fail** followed immediately by a `b` row marked **Pass (retest)** means the same check was repeated after a fix, not that the original failure was erased from the record.
- Rows marked **Not tested** or **Open** are not failures — they are tests that were never run in this lab and should not be read as "passing by default" in any production use of this material.
- The proposed directory script (row 17) is the single largest piece of untested work in this repository. See [scripts/README.md](../scripts/README.md) before using it anywhere.
