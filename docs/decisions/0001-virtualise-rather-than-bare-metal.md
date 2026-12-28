# 0001 — Run Windows Server on a hypervisor, not bare metal

## Status

Decided (for this lab). Not compared against the alternative.

## Context

The available hardware was a single physical virtualisation host. The goal was to build and test an Active Directory domain controller and client join, with room to add more roles or a second server later without reinstalling the host OS each time.

## Decision

Install VMware ESXi 7.0 Update 3 as the host OS, and run Windows Server 2025 as a VM guest (DC01) on top of it, rather than installing Windows Server directly on the hardware.

## Alternatives considered

- **Bare-metal Windows Server:** would avoid the hypervisor layer entirely and remove any virtualisation-related device quirks (see [0003](0003-guest-os-profile.md)). Not tested in this lab.
- **Proxmox VE:** considered during the design review as an alternative free hypervisor. Not tested.
- **Hyper-V Server 2019:** considered during the design review. Not tested.

## Consequences

- ESXi presented virtual devices (EFI, LSI Logic SAS, a supported virtual NIC) to the guest rather than the physical hardware directly. On older server generations, the installer can warn about uncertain future hypervisor support for that CPU generation — worth checking against your own hardware's compatibility list before committing to it.
- A second VM could be added later on the same host without a reinstall — this was exercised only as an "estimated headroom" calculation, not tested with a real second workload.
- DC01 and the hypervisor share the same physical failure domain: when the host went down during a hardware fault, the DC went down with it (see [troubleshooting.md](../troubleshooting.md)).

## What would change this decision

A requirement for guaranteed low-level hardware access (e.g. direct management of RAID or NIC firmware features not exposed through ESXi), or a decision to run Windows Server as the sole workload on dedicated hardware with no plan to add further VMs, would be reasons to reconsider bare metal instead.
