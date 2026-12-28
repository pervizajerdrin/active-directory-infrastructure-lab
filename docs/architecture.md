# Architecture

## Physical hardware

This guide runs on a physical virtualisation host — any server-class machine with hardware virtualisation support (Intel VT-x/VT-d or AMD-V) works. The specifics below describe the class of hardware you need, not a particular model.

| Item | What you need |
|---|---|
| Host | A physical virtualisation host with VT-x and VT-d (or AMD-V/AMD-Vi) support in firmware |
| CPU | A multi-core server processor — this guide was built and tested on a dual-socket system |
| Memory | Enough RAM for the host OS plus each planned VM — 32 GB per domain controller VM, with headroom for the hypervisor itself, is a reasonable minimum |
| Storage | A hardware RAID controller (or equivalent software RAID) presenting at least one logical drive with enough space for the hypervisor and VM disks |
| Network | At least one Ethernet network adapter; a second port is useful for uplink redundancy |
| Out-of-band management | A dedicated management controller (iLO, iDRAC, IPMI, or similar), if your hardware has one — useful for remote console and health monitoring, not required to follow this guide |

Specific firmware versions, serial numbers, asset tags, and exact part numbers aren't included here — they're specific to whatever unit you're using, and don't change how the deployment works.

## Logical architecture

```mermaid
flowchart TB
    subgraph Phys["Physical layer — virtualisation host"]
        CPU["Multi-core server processor(s)<br/>Hardware RAID controller · one or more logical drives<br/>Ethernet network adapter(s) · optional out-of-band management"]
    end
    subgraph Hyp["Hypervisor — VMware ESXi"]
        Net["Management network interface · virtual switch"]
        DS["Datastore (local or shared storage)"]
    end
    subgraph VM["Virtual machine — DC01"]
        Spec["4 vCPU · 32 GB RAM · thin-provisioned disk · EFI firmware"]
        Roles["Windows Server 2025 Standard (Desktop Experience)<br/>AD DS · AD-integrated DNS · Global Catalog<br/>forest ad.example.com"]
    end

    Phys --> Hyp --> VM
```

### Key characteristics

| Characteristic | Note |
|---|---|
| Isolation | DC01 hosts AD DS and integrated DNS only — avoid stacking unrelated application workloads on a domain controller VM. |
| Hardware abstraction | ESXi presents virtual devices to the guest rather than passing through physical hardware directly. A bare-metal installation is the alternative — see [the decision record](decisions/0001-virtualise-rather-than-bare-metal.md) for the trade-off. |
| Resilience | Configure the VM to start automatically with the host. A single host and single controller is a single point of failure; a second controller on separate hardware is the next step beyond this guide's scope. |
| Manageability | The host is managed via the ESXi web client; the guest via its console, Server Manager, and RSAT tools. |

## DC01 virtual machine configuration

| Parameter | Value | Note |
|---|---|---|
| Name | DC01 | |
| Guest OS profile | Windows Server 2019 (64-bit) compatibility profile | Used to host a Windows Server 2025 guest where the hypervisor predates native 2025 support — see [the decision record](decisions/0003-guest-os-profile.md) |
| vCPU / memory | 4 vCPU / 32 GB | A reasonable starting allocation for a lab domain controller; adjust to your hardware |
| Hard disk | Thin provisioned, sized for your AD database, SYSVOL and logs | |
| Disk controller | LSI Logic SAS (or your hypervisor's recommended controller for the guest OS) | |
| Network adapter | A supported virtual NIC for your guest OS (e.g. VMXNET3, where available) | |
| Firmware | EFI | Modern boot; Secure Boot optional |
| CD/DVD | Installer ISO, connect at power-on | |
| Start-up | Automatic with host | |

## Network topology

```mermaid
flowchart LR
    Client["Client workstation<br/>CLIENT01 · Windows 11 Pro<br/>DHCP address · DNS → 192.168.50.20"]
    Router["Gateway router<br/>192.168.50.1<br/>DHCP pool"]
    ESXi["Virtualisation host — ESXI01<br/>192.168.50.10"]
    DC01["DC01 (VM)<br/>AD DS + DNS<br/>192.168.50.20 static · DNS 127.0.0.1"]

    Client <--> Router
    Router <--> ESXi
    ESXi --> DC01
```

### Address plan used in this guide

| Device | IP | Note |
|---|---|---|
| Gateway / router | `192.168.50.1` | DHCP server for the subnet |
| Virtualisation host (ESXI01) | `192.168.50.10` | Static |
| Domain controller (DC01) | `192.168.50.20` | Static |
| Client workstation (CLIENT01) | `192.168.50.100` | DHCP, with DNS pointed at DC01 |

Keep your DHCP pool narrow enough that it doesn't overlap your planned static addresses — reserve the low end of the subnet for infrastructure and start the DHCP pool above it.

## Trade-offs and what this guide doesn't cover

- **Bare metal vs. virtualised:** this guide virtualises the domain controller. A bare-metal install avoids the hypervisor layer entirely but loses the flexibility to add further VMs later — see [the decision record](decisions/0001-virtualise-rather-than-bare-metal.md).
- **Guest OS profile mismatch:** some hypervisor versions don't have a native compatibility profile for the latest guest OS. Running a newer guest under an older profile is a common, generally safe workaround, but it's worth understanding why — see [the decision record](decisions/0003-guest-os-profile.md).
- **Single physical host, single controller:** this guide uses one host and one domain controller, which is enough to demonstrate DNS discovery and domain join, but means the directory and DNS both depend on one piece of hardware. A production deployment needs at least a second domain controller, ideally on separate hardware, before that single point of failure is acceptable.
- **Replication, failover, backup/recovery, and capacity for a given number of users** are real, important topics that this guide doesn't cover — each deserves its own treatment rather than a rushed mention here.
