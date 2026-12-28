# Deployment

A step-by-step build sequence, from the installer to a client domain join. Follow it in order — each step assumes the previous one is done.

## Prerequisites

- A physical virtualisation host with VT-x and VT-d (or AMD-V/AMD-Vi) support enabled in firmware.
- A 16 GB+ USB flash drive and [Rufus](https://rufus.ie/) (or a similar tool) to write the installer image.
- An ESXi installer image with drivers for your specific hardware's RAID controller and network adapters — if your server vendor publishes a custom image bundling their drivers, prefer that over the generic ESXi image.
- A Windows Server 2025 ISO.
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

Write your ESXi installer image to a USB drive with Rufus (or `dd` on Linux/macOS):

| Setting | Typical value |
|---|---|
| Partition scheme | MBR |
| Target system | BIOS or UEFI |
| File system | FAT32, default cluster size |

After writing, check that the drive contains the installer's boot files and, if you're using a vendor-specific image, the driver packages for your RAID controller and NICs.

## 2. Firmware settings

Enter your server's firmware setup utility (commonly F2, F9, F10 or Del at boot, depending on vendor) and confirm:

| Setting | Value | Why |
|---|---|---|
| No-Execute Memory Protection | Enabled | Required by most hypervisors |
| Virtualisation extensions (VT-x / AMD-V) | Enabled | Hardware-assisted virtualisation |
| Hyper-Threading / SMT | Enabled | More logical CPUs for scheduling |
| I/O virtualisation (VT-d / AMD-Vi) | Enabled | Device pass-through support |
| Power profile | Balanced, or your vendor's recommended default | Suitable for a domain controller workload |

If POST reports any hardware faults (power supply, fan, or storage controller warnings), resolve those before continuing — a host that's flagging hardware issues isn't a good place to promote a domain controller. See [troubleshooting.md](troubleshooting.md) for a worked example of a hardware-redundancy fault and what to check.

## 3. Install the hypervisor

1. Boot from the USB installer (usually a one-time boot menu, commonly F11 or F12).
2. Accept the welcome screen and licence.
3. Select your target disk — not the USB installer itself.
4. Set a keyboard layout and a strong root password, stored in a password vault.
5. Acknowledge any CPU support warnings and start the installation.
6. Once complete, remove the USB drive and restart.

## 4. Datastore and installation media

- Open the hypervisor's management interface (typically `https://<host-ip>`) — verify the host's certificate before entering credentials.
- Confirm your datastore is present and has enough free space for your planned VMs.
- Upload the Windows Server 2025 ISO to a dedicated folder on the datastore.

## 5. Create the DC01 virtual machine

| Parameter | Value |
|---|---|
| Guest OS profile | See [architecture.md](architecture.md) for guidance if your hypervisor lacks a native profile for your guest OS |
| vCPU / memory | 4 vCPU / 32 GB (adjust to your hardware) |
| Hard disk | Thin provisioned, sized for AD DS, SYSVOL and logs |
| Disk controller | Your hypervisor's recommended controller for the guest OS |
| Network adapter | A supported virtual NIC for the guest OS |
| Firmware | EFI |
| CD/DVD | Installer ISO, connect at power-on |
| Start-up | Automatic with host |

## 6. Install Windows Server 2025

1. Power on DC01. Watch for the "Press any key to boot from CD or DVD" prompt — it's easy to miss, and missing it can send the VM to a network boot fallback instead. If that happens, reset and try again, pressing a key as soon as the console shows the prompt.
2. Choose your language, then "Install Windows Server" → "I don't have a product key" if you're using an evaluation build.
3. Select Windows Server 2025 Standard (Desktop Experience).
4. Accept the licence, select your target disk, and choose a clean install.
5. Set the built-in Administrator password on first boot.
6. To send Ctrl+Alt+Del to the guest console, most hypervisor consoles need a specific menu action (e.g. Guest OS → Send Keys) rather than the local keyboard shortcut.

## 7. Install Active Directory Domain Services

If the GUI "Add Roles and Features" wizard stalls or hangs at server selection, it's very often a DNS problem on the machine running the wizard, not the role install itself — confirm the machine's own DNS resolution is working before troubleshooting the wizard further.

The role installs cleanly from an elevated PowerShell session either way:

```powershell
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
```

Expect `Success = True`, with AD DS, Group Policy Management, AD DS/LDS tools and the AD PowerShell module installed. The console can sit at a low percentage for a few minutes during data collection — that's normal.

## 8. Promote the first domain controller

| Wizard page | Setting |
|---|---|
| Deployment configuration | Add a new forest — root domain `ad.example.com` |
| Domain controller options | Forest/domain functional level: Windows Server 2025 · DNS server: yes · Global Catalog: yes · RODC: no · set a DSRM password |
| DNS options | A delegation warning is expected and safe to ignore for a new forest on an isolated lab network |
| Additional options | NetBIOS name: `LAB` |
| Paths | Default database, logs and SYSVOL paths are fine for a lab |
| Prerequisites | Expect warnings for "no static IP yet" and "DNS delegation" — both are addressed in the next step |

Completion creates the directory partitions, DNS zones and SYSVOL, then restarts the VM.

## 9. Static addressing and DNS verification

Configure the domain controller's network adapter with a static IPv4 address (`192.168.50.20` in this guide's addressing plan), subnet mask, default gateway, and preferred DNS set to `127.0.0.1` (this is usually set automatically by the promotion wizard).

**Watch for this:** it's a known rough edge that the first attempt to save a static IP configuration doesn't always apply — `ipconfig` can still show an APIPA address (`169.254.x.x`) afterwards. If that happens, re-open the adapter's IPv4 properties, re-enter the same settings, and check again. See [troubleshooting.md](troubleshooting.md) for a worked example.

Verify from the client:

```powershell
ping 192.168.50.20
nslookup ad.example.com 192.168.50.20
nslookup -type=srv _ldap._tcp.dc._msdcs.ad.example.com 192.168.50.20
nltest /dsgetdc:ad.example.com
```

Expect a reply from the ping, resolution to `192.168.50.20`, an SRV record naming `dc01.ad.example.com` on port 389, and a successful DC locator result.

## 10. Join and leave the domain

**Join**

1. On the client: set its DNS server to the domain controller's address (`192.168.50.20`), leave the IP itself on DHCP, untick IPv6, and disable Wi-Fi if it's on a wired connection — any path back to a DNS server that doesn't know about your domain will cause intermittent, confusing failures.
2. System Properties → Change → Domain `ad.example.com` → supply domain admin credentials → restart.
3. After restart, sign in with a domain account and confirm membership (`Get-ComputerInfo` or `systeminfo` will show the domain).

**Leave**

1. Confirm you have access to a local administrator account first — you'll need it once the machine is off the domain.
2. System Properties → Change → Workgroup → supply domain admin credentials → restart.
3. Sign in with the local account.
4. Reset the client's DNS back to automatic and re-enable IPv6.
5. Optional: remove the stale computer object from Active Directory Users and Computers.

## Rollback and recovery notes

- **Role install fails or hangs:** retry via PowerShell rather than the GUI wizard, and confirm the machine's own DNS resolution is healthy first.
- **Static IP falls back to APIPA:** re-apply the same settings a second time — this has been a one-time settings-application fault, not a sign of a deeper configuration problem, in every case observed while building this guide.
- **Client stuck mid-join:** check DNS before anything else — point it at the domain controller, not a router or ISP resolver.
- **Full VM rollback:** snapshot the domain controller VM before promotion if your hypervisor supports it, so you have a clean rollback point if something goes wrong partway through.

## Checklist before you consider this "done"

- [ ] Static IP on the domain controller survives a reboot.
- [ ] A client with DNS pointed at the domain controller can resolve the domain's SRV record.
- [ ] A client can join and leave the domain cleanly.
- [ ] The client's DNS is reset to automatic (or to production DNS servers) after leaving the domain — this is an easy step to forget.
- [ ] Any hardware warnings seen during firmware POST or hypervisor health checks are resolved, not just acknowledged.
