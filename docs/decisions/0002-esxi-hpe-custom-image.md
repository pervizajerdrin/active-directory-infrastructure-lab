# 0002 — Use a vendor custom ESXi image, not the generic VMware image

## Status

Decided.

## Context

Some server hardware needs vendor-specific drivers for its RAID controller, NICs, and out-of-band management integration that the generic VMware ESXi ISO doesn't bundle, particularly on older hardware generations.

## Decision

Where your server vendor publishes a custom ESXi image bundling their drivers, use it instead of the generic image, written to USB with Rufus.

## Alternatives considered

- **Generic VMware ESXi ISO:** would require manually sourcing and injecting storage-controller and NIC drivers after install, with a real risk of the installer not detecting the storage controller at all. Not attempted on this hardware.
- **A newer ESXi major version:** not tested; the installer's CPU support warning specifically concerned future releases, and the server's CPU generation was near the end of its supported life on the hypervisor vendor's compatibility list.

## Consequences

- The vendor's custom image detected the storage controller and network adapters without additional driver work.
- The installer still displayed a CPU support warning on this older hardware, which was acknowledged but not resolved — older CPU generations have an uncertain future on current hypervisor releases.
- Running a hypervisor version past its general support date is a known constraint for any production use of a build like this; it was accepted for lab purposes only.

## What would change this decision

Moving beyond a lab setting would require either a hardware refresh to CPUs within the hypervisor's current support matrix, or accepting and documenting the support risk explicitly as part of a broader operational plan — this guide does neither, since it's scoped to a single-host teaching lab rather than a production deployment.
