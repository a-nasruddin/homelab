# ADR 0003: GNOME Remote Desktop (RDP) instead of RustDesk

- **Status:** Accepted
- **Date:** 2026-12-13

## Context
I need occasional GUI access to the mini PC from a Windows laptop. Ubuntu 26.04 runs GNOME on Wayland only
(no Xorg session). The box is headless most of the time and reboots unattended (kernel updates, power cuts),
so remote access must work from the login screen, with nobody logged in locally.

## Decision
Use **GNOME Remote Desktop in "Remote Login" mode** (RDP, port 3389), reached only over Tailscale, with the
Windows built-in client (`mstsc`). RDP credentials are separate from the Linux account password.

## Alternatives considered
| Option | Why not |
|---|---|
| RustDesk (stable) | On Wayland it can't reach the login screen after a reboot; unattended Wayland support was only a preview build in late 2026 |
| xrdp | The released package no longer starts a GNOME desktop on 26.04 (no X11 session) |
| GNOME "Desktop Sharing" mode | Mirrors an existing local session only; doesn't survive reboots unattended |

## Consequences
- No extra client software on Windows; the phone can use Microsoft's "Windows App".
- Two prompts per login (RDP credentials, then the GDM login).
- A Remote Login session can't take over a desktop that's already logged in locally: log out locally first.
- The self-signed TLS certificate must be checked by fingerprint on first connect.
