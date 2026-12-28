# 0002 — Use the HPE custom ESXi image, not the generic VMware image

## Status

Decided.

## Context

ESXi needs drivers for the server's Smart Array P420i RAID controller, the Broadcom NetXtreme II NICs, and iLO integration. The generic VMware ESXi ISO does not bundle HPE-specific drivers for Gen8-era ProLiant hardware.

## Decision

Use `VMware-ESXi-7.0.3-19482537-HPE-703.0.0.10.9.0.11-Apr2022.iso`, HPE's custom image for this ESXi build, written to USB with Rufus.

## Alternatives considered

- **Generic VMware ESXi ISO:** would require manually sourcing and injecting the P420i (`nhpsa`) and Broadcom drivers after install, with a real risk of the installer not detecting the storage controller at all. Not attempted.
- **ESXi 8.x:** not tested; the installer's CPU support warning specifically concerned future releases, and this generation of Xeon (Sandy Bridge-EP) is near the end of its supported life. VMware's general support for ESXi 7.x itself ended 2 October 2025, which the lab's evaluation build does not resolve.

## Consequences

- The installer detected the Smart Array P420i and Broadcom adapters without additional driver work.
- The installer still displayed a CPU support warning, which was acknowledged but not resolved — this server's CPU generation has an uncertain future on any current ESXi release.
- Running ESXi 7.x past its general support date is a known constraint for any production use of this build; it was accepted for lab purposes only.

## What would change this decision

Moving to production would require either a hardware refresh to CPUs within ESXi's current support matrix, or accepting and documenting the support risk explicitly — this lab does neither, and [docs/production-proposal.md](../production-proposal.md) flags it as a prerequisite rather than a resolved item.
