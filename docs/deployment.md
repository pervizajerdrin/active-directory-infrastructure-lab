# Deployment

A reproducible build sequence for this lab, from the USB installer to a client domain join. Source: sections 9–18 and 22 of the [case study guide](guide/Active-Directory-Case-Study-and-Deployment-Guide.pdf).

## Prerequisites

- An HPE ProLiant server (or compatible hardware) with VT-x and VT-d support enabled in firmware.
- A 16 GB+ USB flash drive and [Rufus](https://rufus.ie/) to write the installer image.
- The HPE custom ESXi image matching your hardware (not the generic VMware image — it bundles the Smart Array, iLO and Broadcom drivers this hardware needs).
- A Windows Server 2025 evaluation ISO.
- A Windows 11 Pro client on the same network segment for the join test.

## Deployment sequence

```mermaid
flowchart LR
    P1["1–2<br/>Media & firmware<br/>USB installer · VT-x/VT-d"]
    P2["3–4<br/>Hypervisor<br/>ESXi install · datastore · media"]
    P3["5<br/>Virtual machine<br/>DC01 · 4 vCPU · 32 GB · EFI"]
    P4["6<br/>Guest OS<br/>Windows Server 2025 Standard"]
    P5["7<br/>AD DS role<br/>Role + management tools"]
    P6["8<br/>DC promotion<br/>New forest · DNS · GC"]
    P7["9<br/>Addressing & validation<br/>Static IP · DNS/SRV queries · client join"]

    P1 --> P2 --> P3 --> P4 --> P5 --> P6 --> P7
```

## 1. Prepare the USB installer

| Setting | Value |
|---|---|
| Image | `VMware-ESXi-7.0.3-19482537-HPE-703.0.0.10.9.0.11-Apr2022.iso` (451 MB) |
| Tool | Rufus 4.15 |
| Target | 16 GB USB flash drive |
| Partition scheme | MBR |
| Target system | BIOS or UEFI |
| File system | FAT32, default cluster size |
| Boot loader | Syslinux (`menu.c32`, `ldlinux.sys`, downloaded by Rufus) |

After writing, verify the drive contains `boot.cfg`, `isolinux.bin`, and the HPE driver files, including `nhpsa.v00` for the P420i RAID controller.

## 2. Firmware settings (F9 — RBSU)

| Path | Setting | Value | Why |
|---|---|---|---|
| System Options → Processor Options | No-Execute Memory Protection | Enabled | Required by ESXi |
| | Intel Virtualization Technology (VT-x) | Enabled | Hardware-assisted virtualisation |
| | Intel Hyper-Threading | Enabled | 32 logical CPUs for scheduling |
| | Intel VT-d | Enabled | I/O virtualisation / device pass-through |
| Power Management | HP Power Profile | Balanced Power and Performance | Default, suitable for a DC workload |

POST detected two processors and 16 enabled cores with Hyper-Threading, alongside two fault codes (1615 — power supply bay 1, and an iLO 4 self-test error). See [troubleshooting.md](troubleshooting.md) for what those meant in this lab.

## 3. Install ESXi

1. F11 boot menu → "One Time Boot to USB DriveKey".
2. Installer boot menu → the HPE custom installer entry.
3. Accept the welcome screen and licence.
4. Target disk: the HP logical volume (838.33 GiB) — **not** the USB installer.
5. Keyboard: US Default. Set and store the root password in a password vault.
6. Acknowledge the CPU support warning (future support for this CPU generation is uncertain).
7. Start the installation (~10 minutes), then remove the USB drive and restart.

## 4. ESXi Host Client and datastore

- Management URL: `https://<esxi-host-ip>` (self-signed certificate — verify the host certificate before entering credentials).
- Datastore: VMFS6, created on the local HP logical drive.
- Upload the Windows Server 2025 ISO (and any AD setup media) to a dedicated ISO folder on the datastore.

## 5. Create the DC01 virtual machine

| Parameter | Value |
|---|---|
| Compatibility | ESXi 7.0 U2 and later (hardware version 19) |
| Guest OS profile | Microsoft Windows Server 2019 (64-bit) |
| vCPU / memory | 4 vCPU / 32 GB |
| Hard disk | 150 GB, thin provisioned |
| Disk controller | LSI Logic SAS |
| Network adapter | E1000e |
| Firmware | EFI |
| CD/DVD | Datastore ISO, connect at power-on |
| Start-up | Automatic with host |

## 6. Install Windows Server 2025

1. Power on DC01. The "Press any key to boot from CD or DVD" prompt shows for only ~5 seconds — if missed, the VM falls back to EFI Network (PXE). If that happens: Actions → Power → Reset, and press a key immediately in the console.
2. Language: English (United States) → Install Windows Server → "I don't have a product key".
3. Image: Windows Server 2025 Standard Evaluation (Desktop Experience).
4. Accept the licence, select the 150 GB disk, choose "Keep nothing" (clean install). Installation takes roughly 18 minutes including a reboot.
5. Set the built-in Administrator password on "Customize settings".
6. To send Ctrl+Alt+Del to the guest, the local keyboard shortcut does not reach the VM — use console Actions → Guest OS → Send keys → Ctrl-Alt-Delete.

## 7. Install Active Directory Domain Services

The role wizard stalled at server selection in this lab (see [troubleshooting.md](troubleshooting.md) for the cause). An elevated PowerShell session was used instead:

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
```

The console can sit at 2% for several minutes during data collection before completing. Expected result: `Success = True`, `Restart Needed = No`, with AD DS, Group Policy Management, AD DS/AD LDS tools and the AD PowerShell module installed.

## 8. Promote the first domain controller

| Wizard page | Setting |
|---|---|
| Deployment configuration | Add a new forest — root domain `corp.local` |
| Domain controller options | Forest/domain functional level: Windows Server 2025 · DNS server: yes · Global Catalog: yes · RODC: no · DSRM password set |
| DNS options | A delegation warning is expected and can be ignored for a new forest on an isolated lab network |
| Additional options | NetBIOS name: `CORP` |
| Paths | Database & logs: `C:\WINDOWS\NTDS` · SYSVOL: `C:\WINDOWS\SYSVOL` |
| Prerequisites | All checks should pass with warnings only for "no static IP yet" and "DNS delegation" |

Completion creates the directory partitions, DNS zones and SYSVOL, then restarts DC01.

## 9. Static addressing and DNS verification

Configure Ethernet0 IPv4: IP `192.168.1.11`, mask `255.255.255.0`, gateway `192.168.1.1`, preferred DNS `127.0.0.1` (set automatically by promotion).

**Known issue:** the first save can silently fail to apply — `ipconfig` then shows an APIPA address (`169.254.x.x`) instead of the static IP. Re-apply the same IPv4 settings a second time and re-check with `ipconfig`. See [troubleshooting.md](troubleshooting.md) for the evidence from this run.

Verify from the client:

```powershell
ping 192.168.1.11
nslookup corp.local 192.168.1.11
nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11
nltest /dsgetdc:corp.local
```

Expect replies in 1–2 ms, resolution to `192.168.1.11`, an SRV record naming `dc01.corp.local` on port 389, and a successful DC locator result.

## 10. Join and leave the domain

**Join**

1. `ncpa.cpl` → Ethernet → IPv4: IP automatic (DHCP), DNS set to `192.168.1.11`. Untick IPv6 and disable Wi-Fi, so the router's DNS cannot be used as a fallback.
2. `sysdm.cpl` → Change → Domain `corp.local` → credentials `CORP\Administrator` → restart.
3. After restart, sign in with a domain account and confirm membership.

**Leave**

1. Confirm you have access to a local administrator account first.
2. `sysdm.cpl` → Change → Workgroup `WORKGROUP` → domain admin credentials → restart.
3. Sign in with the local account.
4. Reset DNS to automatic and re-enable IPv6.
5. Optional: delete the stale computer object in Active Directory Users and Computers → Computers.

## Rollback

- **Role install fails or hangs:** retry via PowerShell (`Install-WindowsFeature`) rather than the GUI wizard; confirm client DNS is not still pointed at the router before retrying a promotion or role install that depends on name resolution.
- **Promotion applied with the wrong forest option:** the wizard can be re-run; nothing in this lab required demoting a controller.
- **Static IP falls back to APIPA:** re-apply the IPv4 settings; this was a one-time settings-application fault in this run, not a configuration error.
- **Client stuck mid-join:** verify DNS points at the DC, not the router, before retrying.
- **Full VM rollback:** DC01 used a thin-provisioned disk with no snapshot taken before promotion in this lab — a production build should snapshot before promotion so this step is actually available.

## Open items

Carried over from section 28 of the guide. Not yet done as of this lab's last recorded state:

| # | Item | Priority |
|---|---|---|
| 1 | Reset laptop DNS to automatic, re-enable IPv6 | High |
| 2 | Replace fan 5 (HP 654752-001), connect both PSUs, fit a PCIe blanking plate | High |
| 3 | Review and test the proposed directory script in [scripts/](../scripts/) before use | High |
| 4 | Rotate all test passwords; store each in a password vault | High |
| 5 | Group Policies for `SG-Staff` (AppLocker, URL filtering, no local admin, restricted Control Panel/CMD) | Medium |
| 6 | Install VMware Tools in DC01; switch NIC to VMXNET3 | Medium |
| 7 | Configure iLO (`192.168.1.30`), update iLO firmware | Medium |
| 8 | ESXi static IP, hostname `esxi01-lab`, licence key | Medium |
| 9 | Decide production domain name (`ad.<company-domain>` recommended) before go-live | Before production |
| 10 | Add DC02 (Site B) — "Add a domain controller to an existing domain" | Before production |
| 11 | Shrink router DHCP range; hand out DC01/DC02 as client DNS | Before production |
| 12 | Backup: Veeam Agent or Windows Server Backup inside the DCs → NAS (free ESXi has no backup API) | Before production |
| 13 | Plan migration from evaluation to a licensed controller | Before production |
