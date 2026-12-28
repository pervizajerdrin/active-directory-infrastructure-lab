# Troubleshooting

Two different address problems showed up in this lab, and at first glance they look like the same bug — "something isn't where I set it." They're not. Different machines, different causes, different fixes. Keeping them apart here because conflating them is exactly how you end up chasing the wrong thing.

## Issue 1 — DC01 fell back to APIPA

Right after I set DC01's static IPv4 address (`192.168.1.11`) during the promotion, the first `ipconfig` check came back with an APIPA address instead: `169.254.212.58`.

Here's the IPv4 properties dialog, set correctly, before the fix actually took:

![Ethernet0 IPv4 properties on DC01, before correction](../assets/dns-ipv4-properties-dc01.png)

And here's what `ipconfig` showed right after:

![ipconfig showing the APIPA address before the fix](../assets/ipconfig-apipa-before-fix.png)

I genuinely don't know why the first save didn't apply — the dialog had the right values in it. Maybe a conflicting DHCP lease on the subnet, maybe something else. Nothing in the captures tells me for sure, so I'm not going to pretend otherwise.

What worked: open the IPv4 properties dialog again, re-enter the exact same settings, save, and check `ipconfig` again.

![ipconfig showing the static address after the fix](../assets/ipconfig-static-after-fix.png)

Second time around it stuck — `192.168.1.11` with a `/24` mask. (You can see a couple of typo'd commands in that capture too, `ipconfigall` and `ipconfiga`, before I got it right.)

## Issue 2 — the laptop's DNS still pointed at the router

This one looked DNS-related from the start, but took a bit to pin down exactly where. The client could ping DC01 fine, but the Add Roles wizard hung at server selection and the domain wouldn't resolve by name.

Turned out the laptop's DNS — both IPv4 and IPv6 — was still pointed at the router. A ping to `192.168.1.11` doesn't touch DNS; it's just an IP. Finding a domain controller by name needs a DNS query for an SRV record, and the router has no idea `corp.local` exists, let alone which machine is its controller.

Fix: point the client's DNS at `192.168.1.11` (DC01), untick IPv6, and turn off Wi-Fi so the router can't slip back in as a fallback.

### A default lookup vs. one sent straight to DC01

Here's the distinction that actually matters: a plain `nslookup`, with no server specified, asks whatever DNS server the client happens to be configured for. While that's the router, the query comes back empty for `corp.local`. Send the exact same query straight to DC01 and it works, because DC01 is the one actually authoritative for that zone:

```powershell
# Fails to resolve anything useful while the client's configured DNS server is the router:
nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local

# Succeeds when sent directly to DC01, which is authoritative for corp.local:
nslookup -type=srv _ldap._tcp.dc._msdcs.corp.local 192.168.1.11
# -> dc01.corp.local, port 389
```

Once I actually changed the client's default DNS server to `192.168.1.11`, instead of just specifying it per query, the plain unqualified lookup started working too, and the join went through.

## The hardware incident

Separate issue entirely, and it threw me off for a bit because the symptom — "AD DC could not be contacted" on the client — sounded DNS-related. It wasn't.

| Time | Event |
|---|---|
| ~15:55 | Fans suddenly very loud. Sensors: PSU 1 red (no input), Fan Block 5 yellow, fan and PSU redundancy lost. Temperatures normal. |
| 15:56 | Clean shutdown: DC01 (Windows), then the ESXi host. |
| ~16:00 | Fan 5 removed — restart loop (HP protection: required fan missing). |
| ~16:10 | Fan 5 re-inserted — server stable, DC01 auto-started. |
| 16:16–16:55 | Fan 5 toggling Running/Degraded. Top cover re-installed. RAID controller 65 → 51 °C. |

Fan module 5 degraded, which tripped HP's fan-redundancy protection and sent the host into a restart loop while the fan was physically out. DC01 was down the whole time, which is all the client was actually seeing — nothing wrong with DNS or the directory itself, the server just wasn't there.

**Sensor readings once the host settled down:**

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

Worth noting: the cover came off and went back on between readings, so these temperatures can't tell me how much the cover itself mattered.

Still on the list: replace fan 5 (HP part 654752-001), get both PSUs onto separate circuits or a UPS, and get iLO onto the lab subnet so I'm not stuck relying on physical console access for health checks.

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
