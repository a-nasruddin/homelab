# ADR 0002: Tailscale instead of router port forwarding

- **Status:** Accepted
- **Date:** 2026-12-13

## Context
The mini PC runs 24/7 at home and must be reachable from my laptop and phone anywhere (SSH, VS Code, RDP,
dashboards). My ISP uses CGNAT, so the home connection has no public IPv4 address that inbound traffic can reach.
Even without CGNAT, forwarding ports 22 or 3389 exposes the machine to constant internet scanning.

## Decision
Use **Tailscale** (WireGuard mesh VPN) on the mini PC, laptop and phone.
- No ports are opened on the router.
- `ufw` allows SSH only from the home LAN and everything only on the `tailscale0` interface.
- Dashboards are shared to the tailnet with `tailscale serve`, never to the internet. `tailscale funnel` is only
  allowed for an authenticated webhook endpoint.
- Key expiry is disabled for the mini PC only (a server), and stays on for client devices.

## Alternatives considered
| Option | Why not |
|---|---|
| Router port forwarding | Doesn't work behind CGNAT; exposes SSH/RDP to the internet |
| Cloudflare Tunnel | Good for publishing web apps, but awkward for SSH/RDP from Windows; ties access to a domain |
| Self-hosted WireGuard on a VPS | More to run and patch; costs money; still needs a relay because of CGNAT |

## Consequences
- Access depends on Tailscale's coordination service (data plane stays peer-to-peer and encrypted).
- New devices must be added to the tailnet; old ones must be removed (monthly check).
- Attack surface from the internet is zero open ports.
