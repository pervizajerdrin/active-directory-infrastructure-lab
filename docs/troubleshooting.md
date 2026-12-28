# Troubleshooting

Two address problems surfaced in this lab. They are easy to conflate because both present as "something isn't where I set it" — but they have different causes, affect different machines, and need different fixes. This page keeps them separate.

## Issue 1 — server-side: DC01 fell back to APIPA

**Symptom:** immediately after configuring DC01's static IPv4 address (`192.168.1.11`) during domain controller promotion, the first `ipconfig` check reported an APIPA address instead: `169.254.212.58`.

**Evidence:**

![ipconfig showing the APIPA address before the fix](../assets/ipconfig-apipa-before-fix.png)

*The IPv4 properties dialog, set to the intended static address and DNS `127.0.0.1`, before the fix took effect:*

![Ethernet0 IPv4 properties on DC01, before correction](../assets/dns-ipv4-properties-dc01.png)

**Cause:** the settings dialog recorded the intended values, but the first save did not apply them to the adapter. The lab's records do not establish why — a conflicting DHCP lease on the same subnet is one possibility, but nothing in the captures confirms it.

**Fix:** re-open the IPv4 properties dialog and re-apply the same settings a second time, then re-check with `ipconfig`.

**Result after the fix:**

![ipconfig showing the static address after the fix](../assets/ipconfig-static-after-fix.png)

`ipconfig` reported `192.168.1.11` with a `/24` mask, after several mistyped commands visible in the capture (`ipconfigall`, `ipconfiga`) before the correct one.

## Issue 2 — client-side: the laptop's DNS still pointed at the router

**Symptom:** the Windows 11 client could ping DC01 successfully, but the Add Roles wizard hung at server selection, and name-based domain discovery did not work.

**Cause:** the client's DNS server was still the router (both its IPv4 and IPv6 DNS), not DC01. A ping to `192.168.1.11` resolves nothing — it addresses the IP directly. Finding a domain controller by domain name requires a DNS query for an SRV record, and the router has no idea that `corp.local` or its domain controller exist.

**Fix:** set the client's DNS server to `192.168.1.11` (DC01), untick IPv6, and disable Wi-Fi so the router's DNS can't be used as a fallback path.

### Comparing a default SRV lookup with a query sent directly to DC01

The distinction that matters here: a default `nslookup` (no server specified) asks whatever DNS server the client is currently configured to use. Pointed at the router, that query returns nothing useful for `corp.local`. The same query, sent explicitly to DC01, succeeds because DC01 is authoritative for the zone:

```powershell
# Fails to resolve anything useful while the client's configured DNS server is the router:
nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local

# Succeeds when sent directly to DC01, which is authoritative for corp.local:
nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11
# -> dc01.corp.local, port 389
```

Once the client's *default* DNS server was changed to `192.168.1.11` (rather than specifying the server per-query), the unqualified form worked too, and the domain join proceeded.

## Hardware incident

A separate, unrelated fault appeared during the lab and was initially confusing because its symptom — "AD DC could not be contacted" on the client — looked DNS-related but was not.

| Time | Event |
|---|---|
| ~15:55 | Fans suddenly very loud. Sensors: PSU 1 red (no input), Fan Block 5 yellow, fan and PSU redundancy lost. Temperatures normal. |
| 15:56 | Clean shutdown: DC01 (Windows), then the ESXi host. |
| ~16:00 | Fan 5 removed — restart loop (HP protection: required fan missing). |
| ~16:10 | Fan 5 re-inserted — server stable, DC01 auto-started. |
| 16:16–16:55 | Fan 5 toggling Running/Degraded. Top cover re-installed. RAID controller 65 → 51 °C. |

**Cause:** fan module 5 degraded, triggering HP's fan-redundancy protection, which restart-looped the host while the fan was physically removed. DC01 was unreachable for the duration, which is what the client saw as "AD DC could not be contacted" — nothing to do with DNS or directory configuration.

**Sensor readings after the host stabilised:**

| Sensor | Value | Status |
|---|---|---|
| Fan blocks 1–4, 6–8 | Running | OK |
| Fan block 5 | Degraded | Replace |
| Power supply 1 / 2 | One powered, one without input | Connect both |
| Inlet ambient | 22 °C | OK |
| CPU 1 / CPU 2 | 40 / 40 °C | OK |
| Memory zones | 24–30 °C | OK |
| Chipset | 45 °C | OK |
| RAID controller (P420i) | 51 °C | OK |
| Exhaust | 29–31 °C | OK |
| RAID logical drive | Normal | OK |

The temperature readings were taken after several changes (cover removed, then reinstalled), so they cannot isolate the effect of the cover on their own.

**Planned actions:** replace fan module 5 (HP part 654752-001), connect both PSUs ideally to separate circuits or a UPS, and move iLO onto the lab subnet for remote health monitoring instead of relying on physical console access.

## Full troubleshooting log

| Problem | Cause | Solution |
|---|---|---|
| VM boots to "EFI Network…" | "Press any key to boot from CD" prompt missed (5 s window) | Reset VM and press a key immediately; optionally set Boot Delay to 5000 ms |
| Ctrl+Alt+Del does nothing in the VM console | The local keyboard shortcut is handled by the laptop, not forwarded to the VM | Console Actions → Guest OS → Send keys → Ctrl-Alt-Delete |
| Typing in the ESXi web console loses characters / no capitals | ESXi web console keyboard handling; cause not fully confirmed | Type slowly; use Caps Lock instead of Shift; package multi-line scripts as an ISO instead of typing them |
| Add Roles wizard hangs at Server Selection | Laptop's DNS was still the router (both IPv4 and IPv6) | Set client DNS to `192.168.1.11`, untick IPv6, disable Wi-Fi |
| DC01 shows `169.254.x.x` | Static IP not applied on first save | Re-apply IPv4 settings; verify with `ipconfig` |
| Accidental ESXi "Edit settings" dialog / two people in one VM console | Console Actions menu left open; clicks and keystrokes from multiple people interfering | Cancel without saving before closing; only one operator in a VM console at a time |
| Laptop: "AD DC could not be contacted" | Fan 5 degraded/removed, cover off, one PSU unpowered — host restart-looping | See the hardware incident above |
