# Active Directory Deployment Guide

### Windows Server 2025 — From Bare Metal to Domain Membership

A practical, hands-on guide to building a small Active Directory lab: virtualising a domain controller on bare-metal hardware, promoting it, and getting a Windows 11 client to actually find and join the domain over DNS.

This isn't a vendor quick-start. It walks through the deployment the way it actually goes the first time — including the two address problems that come up almost every time someone does this for the first time, and how to tell them apart.

## What you'll build

```mermaid
flowchart TB
    subgraph Physical["Physical virtualisation host"]
        subgraph Hyp["Hypervisor — VMware ESXi"]
            DC01["VM: DC01<br/>Windows Server 2025 Standard<br/>AD DS + AD-integrated DNS + Global Catalog"]
        end
    end
    Router["Gateway router<br/>192.168.50.1 — DHCP pool"]
    Client["Windows 11 Pro client<br/>CLIENT01<br/>DHCP address, DNS → 192.168.50.20"]

    Router <--> |"ESXI01 management: 192.168.50.10"| Hyp
    DC01 <--> |"static 192.168.50.20"| Router
    Client <--> |"ping, DNS SRV lookup, domain join"| DC01
    Client <--> |"DHCP"| Router
```

| Role | Name | Address |
|---|---|---|
| Domain | `ad.example.com` | — |
| NetBIOS name | `LAB` | — |
| Gateway / router | — | `192.168.50.1` |
| Virtualisation host | `ESXI01` | `192.168.50.10` |
| Domain controller | `DC01` | `192.168.50.20` |
| Client workstation | `CLIENT01` | `192.168.50.100` |

All of this — the domain, the hostnames, the IP range — is a fictional lab environment set up for this guide. Use it as-is, or swap in your own addressing; just keep it consistent across every step.

## The core lesson: ping isn't DNS

The single most common point of confusion in this kind of deployment: **a successful ping to your domain controller does not mean a client can find your domain.**

A ping to `192.168.50.20` just confirms an IP address answers. It tells you nothing about whether a client can look up a domain *by name*. Joining a domain — and some earlier steps, like the Add Roles wizard's server selection screen — depend on a different kind of lookup: a DNS query for the domain's `_ldap._tcp.dc._msdcs` SRV record. If a client's DNS server doesn't know anything about your domain, that query goes nowhere, no matter how reachable the two machines are over IP.

This shows up in practice as: the client can `ping` the DC fine, but can't join the domain, because its DNS server is still the router (or whatever DNS it had before), not the domain controller. [docs/troubleshooting.md](docs/troubleshooting.md) walks through this exact failure mode, side by side with a second, unrelated issue (a domain controller's static IP not applying on first save) that looks similar but isn't.

## Guide contents

- [docs/architecture.md](docs/architecture.md) — the hardware and virtualisation layer, how it's laid out, and the trade-offs behind common choices (virtualise vs. bare metal, guest OS profiles, RAID/thin provisioning).
- [docs/deployment.md](docs/deployment.md) — the full build sequence, start to finish: USB installer, firmware settings, ESXi install, VM creation, Windows Server install, AD DS, promotion, static addressing, domain join/leave.
- [docs/troubleshooting.md](docs/troubleshooting.md) — the DNS discovery issue above, a separate static-IP/APIPA issue, and a generic hardware-redundancy example, kept clearly apart.
- [docs/validation.md](docs/validation.md) — a checklist of what to verify at each stage, and what each check actually proves (and doesn't).
- [docs/decisions/](docs/decisions/) — short write-ups on the handful of design choices worth explaining: why virtualise, why a particular ESXi image, why a particular guest OS profile, why one domain instead of several.
- [scripts/](scripts/) — an example PowerShell baseline script for OUs, groups, password policy and DNS settings. Treat it as a starting point to read and adapt, not something to run unmodified — see its own README for details.
- [templates/](templates/) — blank templates for a case study, a decision record, a test matrix, or an incident write-up, if you want to document your own build the same way.
- [docs/guide/Active-Directory-Deployment-Guide.pdf](docs/guide/Active-Directory-Deployment-Guide.pdf) — this same guide laid out as a sheet-by-sheet PDF, for offline reading or printing.
- [docs/guide/Active-Directory-Field-Guide.pdf](docs/guide/Active-Directory-Field-Guide.pdf) — a longer, more detailed edition with network topology diagrams, a step-by-step diagnostic flow for domain join failures, and annotated screenshots of the relevant Rufus, ESXi, Windows Server and Microsoft Learn dialogs, each credited to its source.
- [CHANGELOG.md](CHANGELOG.md) — what's changed in this guide over time.

## Scope

This guide covers one virtualisation host, one domain controller, and one client, which is enough to demonstrate DNS discovery and domain join/leave end to end. It does not cover multi-controller replication, failover, backup and recovery, Group Policy design, or anything about capacity planning for a specific number of users — those are real topics, but they're each a guide of their own, and folding them in here would turn a focused lesson into a vague one. Where this guide simplifies something for the sake of a clean example, it says so rather than presenting a shortcut as a best practice.
