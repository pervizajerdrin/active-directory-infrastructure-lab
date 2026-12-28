# Active Directory Infrastructure Lab

A Windows Server 2025 Active Directory lab built on VMware ESXi: DNS discovery, domain membership, and the hardware problems that showed up along the way.

Erdrin Pervizaj · [LinkedIn](https://www.linkedin.com/in/erdrin-pervizaj/) · [dev.to](https://dev.to/erdrinpervizaj) · [YouTube](https://www.youtube.com/@Route-by-Erdrin)

Project ID: EP-INF-2026-001 · Series: Infrastructure Engineering

## The question I was actually trying to answer

My Windows 11 laptop could ping its domain controller, DC01, no problem — 1 to 2 ms, every time. So why couldn't it find the domain?

Those sound like the same thing but they're not. A ping just confirms an IP address answers back. It tells you nothing about whether the client can look up a domain by name. Joining a domain (and a few other things, like the Add Roles wizard's server selection step) needs a different kind of lookup: a DNS query for the domain's `_ldap._tcp.dc._msdcs` SRV record. If that query goes nowhere, it doesn't matter that the two machines can reach each other fine over IP.

That's exactly what was happening. The laptop's DNS server was still set to the router, not to DC01. Pinging an address doesn't touch DNS at all — you're just hitting the IP directly. Finding a domain controller by name does, and as long as the client asked the router for DNS answers, there was no way for it to resolve DC01's SRV record.

## Two separate problems, not one

It's easy to lump these together since they both look like "DNS is broken," but they happened on different machines for different reasons:

**On the server.** Right after promoting DC01, the static address I'd configured (`192.168.1.11`) didn't actually take. `ipconfig` came back with an APIPA address instead, `169.254.212.58`. Reapplying the exact same IPv4 settings a second time fixed it — no idea why the first save didn't stick. Before/after evidence is in [docs/troubleshooting.md](docs/troubleshooting.md).

**On the client.** Once DC01 had the right address, the laptop still couldn't find the domain, because its DNS was pointed at the router. Repointing it at `192.168.1.11` fixed that one.

## The fix

On the client: `ncpa.cpl` → Ethernet → IPv4, set the preferred DNS server to `192.168.1.11`, leave the IP itself on DHCP, untick IPv6, and turn off Wi-Fi so the router's DNS can't sneak back in as a fallback. Name-based discovery only started working after that.

## What actually proved the join worked

| Check | Command | Result |
|---|---|---|
| IP reachability | `ping 192.168.1.11` | Replies in 1–2 ms |
| Domain name resolves | `nslookup corp.local 192.168.1.11` | `192.168.1.11` |
| SRV record (LDAP locator) | `nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11` | `dc01.corp.local`, port 389 |
| Domain controller locator | `nltest /dsgetdc:corp.local` | `\\DC01`, `192.168.1.11` |
| Domain join | `sysdm.cpl` → join `corp.local` | `PartOfDomain = True` |
| Domain leave | `sysdm.cpl` → join `WORKGROUP` | Back in `WORKGROUP` |

I only ran the join and unjoin once, with one client, so treat this as "it works" rather than "it's reliable." And one loose end: after leaving the domain, the client's DNS was still pointing at `192.168.1.11`. I never got around to setting it back to automatic — it's on the [open items list](docs/deployment.md#open-items).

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

Full hardware, firmware and network diagrams are in [docs/architecture.md](docs/architecture.md). Every test I ran against this lab, including the two cases I never closed out, is in [docs/validation.md](docs/validation.md).

## Where things stood when I stopped

| Component | Result |
|---|---|
| ESXi 7.0.3 (build 19482537) on DL360p Gen8 | Installed and running |
| VM DC01 — Windows Server 2025 Standard (Desktop Experience) | Installed, automatic startup |
| AD forest `corp.local` + DNS | Operational |
| DC01 static IP 192.168.1.11 | Configured, verified (after a second apply) |
| Laptop domain join / unjoin | Tested successfully, once |
| OU structure (`CORP` / `Admins` / `Users`), admin account | Created |
| Proposed AD baseline script (Appendix A) | Written, attached to DC01, **never actually run** |
| Group Policies (app & web restrictions) | Planned only, nothing built |
| Hardware: fan 5 degraded, one PSU unpowered | Fan replacement and second power input still pending |

What I didn't test at all: replication, failover, backup recovery, or anything close to real load. This was one host, one controller, one client — it answers the DNS question and nothing more ambitious than that.

## What's in here

- [docs/architecture.md](docs/architecture.md) — the physical hardware, how ESXi is laid out, DC01's config, and why I made the choices I did.
- [docs/deployment.md](docs/deployment.md) — the build sequence I actually followed, prerequisites, verification steps, and what to do if something breaks mid-way.
- [docs/troubleshooting.md](docs/troubleshooting.md) — the server-side APIPA issue and the client-side DNS issue, kept apart, plus the SRV-lookup-vs-direct-query comparison.
- [docs/validation.md](docs/validation.md) — every test, what I expected, what I actually got, and the evidence behind it.
- [docs/production-proposal.md](docs/production-proposal.md) — what a real 50-person rollout might look like (second controller, VLANs, backups). This is a proposal, not something I built or tested.
- [docs/decisions/](docs/decisions/) — short write-ups on the handful of choices that were worth explaining.
- [docs/guide/](docs/guide/) — the original PDF case study this whole repo is based on.
- [assets/](assets/) — the screenshots the docs actually reference.
- [scripts/](scripts/) — the AD baseline script, rebuilt from the guide's appendix since it was never run in the lab. Read the caveats before using it anywhere.
- [templates/](templates/) — blank templates for the next case study, decision record, test matrix or incident write-up.
- [CHANGELOG.md](CHANGELOG.md) — guide revisions on one side, repo changes on the other.

## What this does and doesn't show

This was a single host, single controller, single client, running on evaluation licences the whole way through. What it shows: DNS-based domain discovery and a domain join/leave cycle both work end to end on this hardware, once the DNS configuration is right. What it doesn't show: anything about replication, failover, staying up under load, recovering from a backup, or performance with a real number of users. Where something in the source material didn't add up or I never finished checking it, I left that as-is in [docs/validation.md](docs/validation.md) and [docs/troubleshooting.md](docs/troubleshooting.md) rather than smoothing it over.
