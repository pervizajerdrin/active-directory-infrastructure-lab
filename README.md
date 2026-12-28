# Active Directory Infrastructure Lab

Windows Server 2025 Active Directory lab on VMware ESXi, covering DNS discovery, domain membership and hardware troubleshooting.

Erdrin Pervizaj — [LinkedIn](https://www.linkedin.com/in/erdrin-pervizaj/) · [dev.to](https://dev.to/erdrinpervizaj) · [YouTube](https://www.youtube.com/@Route-by-Erdrin)

Project ID: EP-INF-2026-001 · Series: Infrastructure Engineering

## The question

A Windows 11 Pro laptop could ping its domain controller, DC01, in 1–2 ms. Reachability was never in doubt. But a ping only confirms that an IP address answers — it says nothing about whether the client can *discover* a domain by name. Joining a domain, and operations like the Add Roles wizard's server selection step, depend on a different lookup: a DNS query for the domain's `_ldap._tcp.dc._msdcs` service (SRV) record.

**Why could the laptop ping DC01 but still fail to find `corp.local`?**

Because the laptop's DNS server was still the router, not DC01. A ping to a known IP address does not need DNS at all. Finding a domain controller by domain name does. As long as the client queried the router for DNS, it had no way to resolve the SRV record that names DC01, even though the two machines could reach each other over IP the whole time.

## The DNS finding

Two separate address problems showed up during the build, and it's worth keeping them apart:

1. **Server-side:** immediately after promoting DC01 as a domain controller, the static address I had configured (`192.168.1.11`) didn't take. `ipconfig` reported an APIPA address, `169.254.212.58`, instead. Reapplying the same IPv4 settings a second time fixed it — see [docs/troubleshooting.md](docs/troubleshooting.md) for the before/after evidence.
2. **Client-side:** with DC01 correctly addressed, the laptop still couldn't locate the domain while its DNS server pointed at the router. Pointing the client's DNS at `192.168.1.11` (DC01) resolved it.

## The fix

On the Windows 11 client: `ncpa.cpl` → Ethernet → IPv4 → set the preferred DNS server to `192.168.1.11`, leave IPv4 addressing on DHCP, untick IPv6, and disable Wi-Fi so the router's DNS can't be used as a fallback. Only after that change did name-based discovery work.

## What proved the join worked

| Check | Command | Result |
|---|---|---|
| IP reachability | `ping 192.168.1.11` | Replies in 1–2 ms |
| Domain name resolves | `nslookup corp.local 192.168.1.11` | `192.168.1.11` |
| SRV record (LDAP locator) | `nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11` | `dc01.corp.local`, port 389 |
| Domain controller locator | `nltest /dsgetdc:corp.local` | `\\DC01`, `192.168.1.11` |
| Domain join | `sysdm.cpl` → join `corp.local` | `PartOfDomain = True` |
| Domain leave | `sysdm.cpl` → join `WORKGROUP` | Back in `WORKGROUP` |

The join and unjoin were each tested once, with one client. At the last recorded check, the client's DNS setting still pointed at `192.168.1.11` after leaving the domain — restoring automatic DNS was left outstanding (see [Open items](docs/deployment.md#open-items)).

## Lab topology

```mermaid
flowchart TB
    subgraph Physical["HPE ProLiant DL360p Gen8 — 2× Xeon E5-2680, 96 GB RAM, Smart Array P420i"]
        subgraph Hyp["VMware ESXi 7.0 Update 3 (HPE custom image)"]
            DC01["VM: DC01<br/>Windows Server 2025 Standard<br/>AD DS + AD-integrated DNS + Global Catalog<br/>4 vCPU · 32 GB · 150 GB thin"]
        end
    end
    Router["ZTE F680 router / gateway<br/>192.168.1.1 — DHCP .2–.254"]
    Client["Windows 11 Pro client<br/>DHCP address, DNS → 192.168.1.11"]

    Router <--> |"ESXi vmk0: 192.168.1.3 (DHCP)"| Hyp
    DC01 <--> |"static 192.168.1.11"| Router
    Client <--> |"ping, DNS SRV lookup, domain join"| DC01
    Client <--> |"DHCP"| Router
```

See [docs/architecture.md](docs/architecture.md) for the full hardware, firmware and network diagrams, and [docs/validation.md](docs/validation.md) for every test run against this lab, including the two still-open cases.

## Results summary

| Component | Result |
|---|---|
| ESXi 7.0.3 (build 19482537) on DL360p Gen8 | Installed and running |
| VM DC01 — Windows Server 2025 Standard (Desktop Experience) | Installed, automatic startup |
| AD forest `corp.local` + DNS | Operational |
| DC01 static IP 192.168.1.11 | Configured, verified (after a second apply) |
| Laptop domain join / unjoin | Tested successfully, once |
| OU structure (`CORP` / `Admins` / `Users`), admin account | Created |
| Proposed AD baseline script (Appendix A) | Prepared, attached to DC01 — **not yet executed** |
| Group Policies (app & web restrictions) | Planned only |
| Hardware: fan 5 degraded, one PSU unpowered | Fan replacement and second power input pending |

Replication, failover, backup recovery, and performance for 50 users were **not tested** — this was a single host, single controller, single client lab.

## Repository guide

- [docs/architecture.md](docs/architecture.md) — physical hardware, ESXi layout, DC01 configuration, and the trade-offs behind them.
- [docs/deployment.md](docs/deployment.md) — the reproducible build sequence, with prerequisites, verification steps and rollback notes.
- [docs/troubleshooting.md](docs/troubleshooting.md) — the server APIPA issue and the client DNS issue, kept separate, with the SRV-lookup-vs-direct-query comparison.
- [docs/validation.md](docs/validation.md) — every test run: expected result, actual result, status, and evidence reference.
- [docs/production-proposal.md](docs/production-proposal.md) — the proposed 50-person design (second controller, VLANs, backups, rollout). Labelled as proposal throughout — none of it was tested.
- [docs/decisions/](docs/decisions/) — short decision records for the choices that mattered.
- [docs/guide/](docs/guide/) — the original case study and deployment guide (PDF) this repository is built from.
- [assets/](assets/) — sanitised screenshots referenced from the docs.
- [scripts/](scripts/) — the proposed AD baseline script, reconstructed from the guide's appendix. Untested; do not run against a live system without review.
- [templates/](templates/) — reusable Markdown templates for future case studies, decision records, test matrices and incident reports.
- [CHANGELOG.md](CHANGELOG.md) — guide revisions and repository releases, kept separate.

## Scope and limitations

This was a single-host, single-controller, single-client lab built on evaluation software (60-day ESXi evaluation, 180-day Windows Server evaluation). It demonstrates that DNS-based domain discovery and domain join/leave work end to end on this hardware. It does not demonstrate replication, failover, sustained availability, backup recovery, or performance at any meaningful user count. Where the source material disagreed with itself or left a result unverified, that is flagged in place rather than resolved by assumption — see [docs/validation.md](docs/validation.md) and [docs/troubleshooting.md](docs/troubleshooting.md).
