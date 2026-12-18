# ADR 0005: cert-manager issues the Chaos Mesh certificates

- **Status:** Accepted
- **Date:** 2026-12-19

## Context
The Chaos Mesh Helm chart creates its webhook CA and certificates with random values every time it is
rendered. ArgoCD renders charts itself and can render more than once during a sync (for example on a retry).
In the Phase 6 rebuild drill, the `chaos-mesh-webhook-certs` Secret and the `chaos-mesh-mutation` webhook
were applied 23 s apart from different renders. Their CAs did not match, so every chaos experiment was
rejected with `x509: certificate signed by unknown authority`. The first install worked only by luck.

## Decision
Install **cert-manager** (jetstack chart v1.22.0) as its own ArgoCD app (sync wave -1), and set
`webhook.certManager.enabled: true` in the Chaos Mesh app. cert-manager then issues the webhook and
chaos-daemon certificates, and its CA injector writes the matching CA into the webhook configurations.
The certificates no longer depend on how often ArgoCD renders the chart.

## Alternatives considered
| Option | Why not |
|---|---|
| Fixed certs in Helm values (`webhook.caBundlePEM`/`crtPEM`/`keyPEM`) | Puts a private key in Git, or needs SOPS plus a manual renewal process |
| Delete the secret and webhooks after each bad sync | Manual and not repeatable; the rebuild drill would stay flaky |
| ArgoCD `ignoreDifferences` on the Secret and webhooks | Hides the drift but doesn't stop a mismatched pair being applied |

## Consequences
- About +100–150 MB RAM for three small pods (controller, webhook, cainjector) on a 16 GB host.
- cert-manager is now available for later needs (for example TLS on the ingress).
- `controllerManager.chaosdSecurityMode: false` (chaosd runs only on physical machines, which this lab
  doesn't use). With it on, the chart still generated a random chaosd client-cert Secret and a random
  `rollme` pod annotation on every render, so each ArgoCD re-render restarted the controller. Now every
  render is identical.
- The chaos-mesh app needs `SkipDryRunOnMissingResource=true` and retries, because on a fresh cluster the
  Certificate and Issuer CRDs may not exist yet when it first syncs.
