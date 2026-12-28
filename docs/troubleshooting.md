# Troubleshooting

Two different address problems come up often enough in this kind of deployment that they're worth covering on their own, plus a generic example of a hardware-redundancy fault. They look similar at first glance — both can look like "DNS is broken" — but they happen on different machines, for different reasons, and need different fixes. Keeping them apart here is the point: conflating them is exactly how you end up chasing the wrong thing.

## Issue 1 — the domain controller falls back to an APIPA address

**Symptom:** right after configuring a domain controller's static IPv4 address during promotion, the first `ipconfig` check comes back with an APIPA address instead — something in the `169.254.0.0/16` range — rather than the address you configured.

```
C:\Windows\system32>ipconfig

Windows IP Configuration

Ethernet adapter Ethernet0:

   Connection-specific DNS Suffix  . :
   Autoconfiguration IPv4 Address. . : 169.254.33.201
   Subnet Mask . . . . . . . . . . . : 255.255.0.0
   Default Gateway . . . . . . . . . :
```

**Cause:** the IPv4 properties dialog can record the values you typed without the first save actually applying them to the adapter. This has been observed as a one-time fault on first apply, not a sign of a deeper network or driver problem — but it's worth checking for a conflicting DHCP lease on the same subnet if it happens repeatedly.

**Fix:** re-open the adapter's IPv4 properties, re-enter the exact same settings, save again, and recheck:

```
C:\Windows\system32>ipconfig

Windows IP Configuration

Ethernet adapter Ethernet0:

   Connection-specific DNS Suffix  . :
   IPv4 Address. . . . . . . . . . . : 192.168.50.20
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : 192.168.50.1
```

The second attempt applies cleanly.

## Issue 2 — the client's DNS still points at the router

**Symptom:** the Windows 11 client can `ping` the domain controller successfully, but the Add Roles wizard hangs at server selection, and the domain won't resolve by name.

**Cause:** the client's DNS server — IPv4 and IPv6 both — is still pointing at the router (or whatever DNS it had before), not the domain controller. A ping to `192.168.50.20` doesn't touch DNS at all; it's addressing the IP directly. Finding a domain controller by name needs a DNS query for an SRV record, and a router with no idea `ad.example.com` exists can't answer that.

**Fix:** point the client's DNS at the domain controller (`192.168.50.20`), untick IPv6, and disable Wi-Fi if the machine is also wired, so there's no fallback path back to a DNS server that doesn't know about your domain.

### A default lookup vs. one sent straight to the DC

Here's the distinction that actually matters: a plain `nslookup`, with no server specified, asks whatever DNS server the client happens to be configured for. While that's the router, the query comes back empty for `ad.example.com`. Send the same query straight to the domain controller and it works, because the domain controller is authoritative for that zone:

```powershell
# Comes back empty while the client's configured DNS server is the router:
nslookup -type=srv _ldap._tcp.dc._msdcs.ad.example.com

# Succeeds when sent directly to the domain controller, which is authoritative for the zone:
nslookup -type=srv _ldap._tcp.dc._msdcs.ad.example.com 192.168.50.20
# -> dc01.ad.example.com, port 389
```

Once the client's *default* DNS server is actually changed to the domain controller, rather than just specifying it per query, the unqualified form works too, and the domain join proceeds.

## A generic hardware-redundancy example

Separate from both of the above: server hardware with redundant fans or power supplies will protect itself if that redundancy is lost — for example, a degraded fan module can trigger a vendor's fan-redundancy protection and send the host into a restart loop while the fan is out, or a single powered PSU with no backup input is a one-fault-away situation. While a host is down or restart-looping, any VM on it — including a domain controller — is unreachable, which client-side will often surface as a vague "domain controller could not be contacted" error that has nothing to do with DNS or directory configuration.

If you see that error on a client, check the physical host's own health (fans, PSU status, temperatures) before you go looking for a DNS or AD problem. Most server hardware exposes this through a dedicated management controller (iLO, iDRAC, IPMI) independent of whether the OS is even running.

**General good practice, not tied to any specific hardware:**
- Connect both power supplies, ideally to separate circuits or a UPS, if your server has dual PSUs.
- Replace degraded fan modules rather than running in a degraded state — most server chassis will restart-loop or throttle to protect themselves otherwise.
- Put your out-of-band management controller on a reachable management network so you can check hardware health without needing physical console access.

## Troubleshooting log

| Problem | Cause | Solution |
|---|---|---|
| VM boots to a network boot fallback instead of the installer | "Press any key to boot from CD/DVD" prompt missed | Reset the VM and press a key as soon as the prompt appears |
| Ctrl+Alt+Del does nothing in the VM console | The local keyboard shortcut isn't forwarded to the VM by most hypervisor consoles | Use the console's "Send Keys" or equivalent action instead of the local shortcut |
| Typing in a web-based hypervisor console drops characters or capitals | Browser/console keyboard handling varies | Type slowly; for multi-line scripts, package them as an ISO or use copy/paste instead of typing |
| Add Roles wizard hangs at Server Selection | The machine's own DNS still points at a server with no knowledge of your domain | Point DNS at the domain controller, untick IPv6, disable Wi-Fi |
| Domain controller shows a `169.254.x.x` address | Static IP not applied on first save | Re-apply the same IPv4 settings; verify with `ipconfig` |
| Client: "domain controller could not be contacted" | Host-level hardware fault (fan, PSU) taking the DC's host down | See the hardware-redundancy example above |
