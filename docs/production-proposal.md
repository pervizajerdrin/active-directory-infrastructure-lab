# Production proposal (not tested)

Everything on this page is a proposal carried over from the guide's scope and open-items sections. None of it was built or tested in the lab this repository documents — it describes a possible path from a one-host, one-client lab to a design that could support about 50 users. Treat every figure here as a planning estimate, not a measured result.

## Proposed design for ~50 users

- **Two domain controllers** instead of one: DC01 (Site A, primary) and a proposed DC02 (Site B, backup), added via "Add a domain controller to an existing domain". The lab did not test replication or failover between them.
- **Licensing:** the quoted hardware was two HP ProLiant DL360e/p Gen8 servers at 64 GB RAM each, Windows Server 2025 installation and activation, and 50 Windows Server User CALs. The quotation totalled 7,565 (currency as given in the source quote) for those listed items; it does not measure the cost of the single host actually built and tested.
  - Under physical-core licensing, each fully-licensed host (16 physical cores) permits two Windows Server virtual environments under Standard edition, or unlimited under Datacenter.
  - Eligible subscriptions with active Software Assurance also allow a per-VM licensing model.
  - Microsoft does not support in-place conversion of an evaluation domain controller to retail licensing. The documented path is: add a licensed controller, transfer any operations master (FSMO) roles to it, then remove AD DS from the evaluation server. This lab did not perform that migration.
- **VLAN segmentation:** not present in the lab (flat `192.168.1.0/24`). A production rollout would need to separate server, workstation and management traffic — this repository does not propose a specific VLAN scheme beyond flagging it as a prerequisite.
- **Backup plan:** Veeam Agent or Windows Server Backup running inside the domain controllers, targeting NAS storage. Free/evaluation ESXi has no backup API, which constrains host-level backup options.
- **DHCP range:** the router currently leases `192.168.1.2`–`192.168.1.254`, which overlaps the planned static server addresses. A proposed narrower pool (`.100`–`.254`) would leave room for DC01, DC02, the ESXi host and iLO as static addresses, with DC01/DC02 handed out as client DNS servers. Not applied in the lab.
- **Group Policy baseline (planned, not built):**
  - AppLocker restricting standard users to Chrome, Teams, Outlook and Microsoft 365 only.
  - Browser/web filtering (block list covering YouTube, Netflix, TikTok, Instagram, Facebook as examples).
  - No local administrator rights for standard users; restricted Control Panel and CMD access.
  - Security baselines generally (not specified beyond this).
- **Domain naming for production:** the lab used `corp.local`, an alias with no real registration behind it. Microsoft's guidance recommends a subdomain of a registered domain (e.g. `ad.<company-domain>`) for organisations with an existing internet domain — this should be decided before any production go-live, not reused from the lab name.

## Rollout estimate (planning only)

This is a sequencing estimate based on the open items carried over from the lab, not a committed schedule:

1. Hardware remediation: replace fan 5, connect both PSUs to separate circuits/UPS, firmware updates (iLO). **Prerequisite** — the lab's host was not stable enough for unattended production use at the time of writing.
2. Execute and verify the proposed directory baseline script (see [scripts/](../scripts/)) against a disposable test OU first, not directly against production objects.
3. Build and join DC02; verify replication with `repadmin /replsummary` before relying on it.
4. Apply Group Policy baseline; pilot with a small group before wider rollout.
5. Migrate from evaluation to licensed Windows Server per Microsoft's documented path (add licensed DC → transfer FSMO roles → decommission evaluation DC).
6. Cut over DNS and DHCP ranges, re-point clients, decommission the lab's flat addressing scheme.

No duration estimates are given for these steps — the lab provides no basis for estimating them, and inventing figures here would misrepresent the source material.

## What this proposal does not cover

- VLAN design details, firewall rules, or a specific IP addressing plan beyond what is noted above.
- A tested disaster-recovery runbook (see the backup plan above — it names a tool, not a tested procedure).
- Any performance or capacity data for 50 concurrent users; none was collected.
- A cost estimate beyond the hardware/licensing quote already recorded in the source guide.
