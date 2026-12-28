# 0003 — Configure DC01 under the "Windows Server 2019" guest OS profile

## Status

Decided, and explicitly flagged as a label mismatch rather than a clean fit.

## Context

The VM actually runs Windows Server 2025. This lab's ESXi version predates that release, so its guest OS compatibility list does not include a native "Windows Server 2025" profile.

## Decision

Create DC01 using the "Microsoft Windows Server 2019 (64-bit)" guest OS profile in ESXi, and install Windows Server 2025 inside it.

## Alternatives considered

- **A newer ESXi version with native 2025 guest support:** not evaluated — the lab was scoped to this specific ESXi build (see [0002](0002-esxi-hpe-custom-image.md)). If your hypervisor already has a native profile for your guest OS, use it instead of this workaround.
- **A different legacy profile** (e.g. "Windows Server 2016"): not tested; 2019 was chosen because it exposed the combination of virtual devices (EFI firmware, LSI Logic SAS controller, E1000e network adapter) that the test treated as adequate for a 2025 guest.

## Consequences

- The VM booted, installed Windows Server 2025 cleanly, and completed every test recorded in this repository (role install, promotion, static addressing, client join) under this profile.
- This establishes only that **this specific combination** of profile and guest OS booted and passed the recorded checks — it does not establish that the "2019" profile is a recommended or fully compatible target for a 2025 guest in general. Anyone replicating this build should expect the same label mismatch, not treat it as resolved.
- `docs/architecture.md` documents this explicitly so the mismatch isn't mistaken for a data error later.

## What would change this decision

Upgrading the ESXi host to a version with native Windows Server 2025 guest support would remove the need for this workaround entirely.
