# Validation

A checklist for verifying your own build at each stage, plus notes on what each check actually proves — and what it doesn't. Run these in order; several depend on the step before having succeeded.

| # | Check | How to run it | What a pass looks like | What it proves |
|---|---|---|---|---|
| 1 | Firmware/virtualisation support | Enter firmware setup, confirm VT-x/VT-d (or AMD-V/AMD-Vi) | Settings enabled, no unresolved hardware warnings | The host can run a hypervisor; any flagged hardware fault should be resolved first |
| 2 | Hypervisor installed | Boot the host, browse to its management interface | Management UI loads over HTTPS | The hypervisor is running |
| 3 | Datastore and media ready | Check available datastore space; confirm ISO uploaded | Enough free space for planned VMs; ISO present | You can create and boot VMs |
| 4 | VM created to spec | Review VM settings in the hypervisor UI | vCPU, RAM, disk, firmware match your plan | The VM is configured correctly before OS install |
| 5 | Guest OS installed | Complete Windows Setup | Sign-in screen reached | The base OS is installed and bootable |
| 6 | AD DS role installed | `Install-WindowsFeature AD-Domain-Services -IncludeManagementTools` | `Success = True`, no restart required | The role and management tools are present |
| 7 | Domain controller promoted | Run the promotion wizard | Wizard completes, server restarts into the new domain | A forest, domain, and DNS zone exist |
| 8 | Static IP applied | `ipconfig` after setting a static address | Configured address shown, not an APIPA (`169.254.x.x`) address | The DC has a stable address other machines can rely on — see [troubleshooting.md](troubleshooting.md) if this fails on the first attempt |
| 9 | Client can reach the DC over IP | `ping <dc-ip>` | Replies received | Basic IP connectivity — **not** a DNS or domain check |
| 10 | Domain name resolves | `nslookup ad.example.com <dc-ip>` | Resolves to the DC's IP | DNS is answering for the zone, when queried directly |
| 11 | SRV record is discoverable | `nslookup -type=srv _ldap._tcp.dc._msdcs.ad.example.com <dc-ip>` | Returns the DC's hostname and port 389 | A client could, in principle, locate the DC by name |
| 12 | DC locator succeeds | `nltest /dsgetdc:ad.example.com` | Returns the DC's name and address | Domain discovery works end to end for this client |
| 13 | Domain join succeeds | System Properties → join the domain | `PartOfDomain = True` after restart | The client is a domain member |
| 14 | Domain leave succeeds | System Properties → join a workgroup | Client reports the workgroup name, local sign-in works | The client cleanly left the domain |
| 15 | Client DNS reset after leaving | Check the client's DNS settings post-leave | Set back to automatic (or your production DNS) | Easy to forget — a client that left the domain but still points at the DC for DNS is a loose end, not a failure of the join/leave itself |

## Reading this table

Row 9 (ping) and rows 10–12 (name resolution) are deliberately separate rows, not one combined check — that's the whole point of this guide's central lesson. A pass on row 9 tells you nothing about whether rows 10–12 will pass; treat them as independent checks, because they test independent things.

This checklist covers one host, one domain controller, one client. It says nothing about replication, failover, backup recovery, or behaviour under real load — those need their own test plan, built against an environment with more than one domain controller to actually exercise. Don't read a clean run through this table as evidence of production readiness; it's evidence that the deployment steps in this guide work as described.
