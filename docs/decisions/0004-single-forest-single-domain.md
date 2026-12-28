# 0004 — Single forest, single domain, single controller

## Status

Decided for the lab. Explicitly out of scope for production readiness.

## Context

The test objective was narrow: confirm that a Windows 11 client can discover a domain controller via DNS and complete a domain join/leave cycle. A single client needs only one domain to join.

## Decision

Build one forest (`ad.example.com`), one domain, and one domain controller (DC01). No second domain, no second forest, no additional controller.

## Alternatives considered

- **A second domain controller (DC02) from the start:** would add redundancy, but was deferred — the lab's single-host scope covered demonstrating DNS discovery and domain join/leave, not high availability.
- **Child domain or separate tree:** not considered; nothing in the test objective required more than one domain.

## Consequences

- Replication was never exercised — there is nothing to replicate to.
- DC01 is a single point of failure for both AD DS and DNS in this lab; the hardware fault example in [troubleshooting.md](../troubleshooting.md) demonstrates this directly — when the host goes down, the directory and DNS are both unavailable until it comes back up.
- This decision is the main reason [docs/validation.md](../validation.md) marks replication, failover and backup recovery as not tested rather than passing.

## What would change this decision

Any use of this design beyond a single-host teaching lab requires at least a second controller, ideally on separate hardware, before the single-point-of-failure risk is acceptable.
