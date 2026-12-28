# Architecture

Source: *Active Directory case study and deployment guide*, sections 3–8 ([docs/guide](guide/Active-Directory-Case-Study-and-Deployment-Guide.pdf)).

## Physical hardware

| Item | Value |
|---|---|
| Model | HP ProLiant DL360p Gen8 (Product ID 654081-B21) |
| BIOS | P71 (05/21/2018), backup ROM 09/08/2013 |
| CPU | 2× Intel Xeon E5-2680 @ 2.70 GHz (Sandy Bridge-EP), 16 cores / 32 threads |
| Memory | 96 GB (98,304 MB) |
| RAID controller | HP Smart Array P420i, 2 GB FBWC, firmware 8.32, 1 logical drive |
| Logical drive | 838.33 GiB — previously an Ubuntu install, repurposed for ESXi + datastore1 (710 GB) |
| Network | PCIe Broadcom NetXtreme II, 2 ports (port 1 data, port 2 spare). FlexibleLOM bay empty. |
| Management | iLO 4 Standard, firmware 2.61 |
| Power | 2 hot-plug PSUs — only one connected during the test |
| Fans | 8 fan modules — fan 5 degraded during the test (see [troubleshooting.md](troubleshooting.md)) |

### Rear-panel interfaces used in this deployment

| # | Interface | Use in this deployment |
|---|---|---|
| 1 | PCIe NIC — Port 1 (RJ-45, 1 GbE) | Connected — ESXi management (vmk0) and VM traffic |
| 2 | PCIe NIC — Port 2 (RJ-45, 1 GbE) | Unused — reserved for uplink redundancy |
| 3 | FlexibleLOM bay | Not populated |
| 5 | VGA (DE-15) | Connected — local monitor |
| 6 | Serial port (DB-9) | Unused |
| 7 | iLO 4 dedicated network port | Connected — IP still to be moved into the lab subnet |
| 9 | USB 2.0 ports (rear) | Connected — keyboard; installer USB during setup |
| 10/11 | Cabled PSU, AC input | Powered, connected |
| 12 | Second PSU | No input — connect to a separate circuit / UPS |

## Logical architecture

```mermaid
flowchart TB
    subgraph Phys["Physical layer — HPE ProLiant DL360p Gen8"]
        CPU["2× Xeon E5-2680 (16c/32t) · 96 GB RAM<br/>Smart Array P420i (2 GB FBWC) · 838.33 GiB logical drive<br/>2-port 1 GbE · iLO 4"]
    end
    subgraph Hyp["Hypervisor — VMware ESXi 7.0 Update 3 (HPE custom image)"]
        Net["vmk0 management · vSwitch0 'VM Network'"]
        DS["datastore1 (VMFS6, 710 GB)"]
    end
    subgraph VM["Virtual machine — DC01"]
        Spec["4 vCPU · 32 GB RAM · 150 GB thin · EFI · LSI SAS · E1000e"]
        Roles["Windows Server 2025 Standard (Desktop Experience)<br/>AD DS · AD-integrated DNS · Global Catalog<br/>forest corp.local"]
    end
    Head["Estimated headroom (potential allocation, untested):<br/>~60 GB RAM · ~560 GB storage · second Windows Server VM"]

    Phys --> Hyp --> VM
    VM -.-> Head
```

### Key characteristics

| Characteristic | Note |
|---|---|
| Isolation | DC01 hosted AD DS and integrated DNS only. No other application workloads ran on DC01. |
| Hardware abstraction | ESXi presented virtual devices to the guest. A bare-metal installation was not tested. |
| Resilience | The VM starts automatically with the host. A second DC on a second host is planned but out of scope for this lab. |
| Manageability | Host managed via the ESXi web client; guest managed via the browser console, Server Manager and RSAT tools. |

The spare memory and storage shown above are estimates from the datastore and VM configuration views; no second workload was run to confirm them.

## DC01 virtual machine configuration

| Parameter | Value | Note |
|---|---|---|
| Name | DC01 | |
| Compatibility | ESXi 7.0 U2 and later (hardware version 19) | |
| Guest OS profile | Microsoft Windows Server 2019 (64-bit) | Selected for the Windows Server 2025 guest — see [decision record](decisions/0003-guest-os-profile.md) |
| vCPU / memory | 4 vCPU / 32 GB | Lab allocation; no load test performed |
| Hard disk | 150 GB, thin provisioned | `[datastore1] DC01/` |
| Disk controller | LSI Logic SAS | Native driver in Windows setup |
| Network adapter | E1000e on "VM Network" | VMXNET3 remained a proposed change — see [Open items](deployment.md#open-items) |
| Firmware | EFI | Modern boot; Secure Boot optional |
| CD/DVD | Datastore ISO, connect at power-on | |
| Start-up | Automatic with host | DC01 restarted with the host during the recorded hardware incident |

## Network topology

```mermaid
flowchart LR
    Client["Admin workstation<br/>Windows 11 Pro<br/>DHCP address · DNS → 192.168.1.11"]
    Router["Router / gateway<br/>ZTE F680 · 192.168.1.1<br/>DHCP .2–.254"]
    ESXi["ESXi host — vmk0<br/>192.168.1.3 (DHCP)<br/>(.10 static planned)"]
    DC01["DC01 (VM)<br/>AD DS + DNS<br/>192.168.1.11 static · DNS 127.0.0.1"]
    iLO["iLO 4<br/>planned 192.168.1.30"]

    Client <--> Router
    Router <--> ESXi
    ESXi --> DC01
    Router -.-> iLO
```

### Physical connections during the test

| Server port | Connected to | Purpose |
|---|---|---|
| PCIe NIC PORT 1 | Router LAN4 | ESXi management and VM traffic |
| iLO port (next to blue UID LED) | Router LAN2 | Remote management (needs IP change via F8) |
| VGA | Monitor | Local console |
| Rear USB | Keyboard, installer USB stick | Local input and installation media |
| PSU 1 / PSU 2 | One power cable only | Redundancy lost — see [troubleshooting.md](troubleshooting.md) |

### Address assignments

| Device | IP | Interface |
|---|---|---|
| ZTE F680 router (gateway, DHCP .2–.254) | 192.168.1.1 | Gateway |
| ESXi host (vmk0) | 192.168.1.3 (DHCP) | LAN1 |
| DC01 (VM) | 192.168.1.11 (static) | virtual E1000e |
| Client workstation (Windows 11 Pro) | 192.168.1.2 (DHCP) | LAN4 — Port 1 |
| iLO 4 | [address withheld] (old static — not reachable) | LAN2 (cable added) |

The router's DHCP range (`.2`–`.254`) overlaps the planned static server addresses. A narrower pool (`.100`–`.254`) was proposed but not applied — see [docs/production-proposal.md](production-proposal.md).

## Trade-offs and what was not tested

- **Bare metal vs. virtualised:** ESXi presented virtual devices to Windows Server 2025; a bare-metal installation of the same OS was not compared.
- **Guest OS profile mismatch:** the VM is configured under ESXi's "Windows Server 2019" compatibility profile because that was the profile that exposed the right virtual devices (EFI, LSI Logic SAS, E1000e) to the 2025 guest. This is a configuration label mismatch, not the installed OS — see the [decision record](decisions/0003-guest-os-profile.md).
- **Single physical host:** DC01 and its DNS service share the one physical server. When that host restarts, the directory and name resolution both depend on the same hardware recovering together. A second controller, replicated DNS, and recovery from backup remain untested.
- **Single client, single domain:** the lab provides no estimate of capacity for 50 users, sustained availability, or performance on different hardware.
