#!/usr/bin/env bash
# End-to-end checks for the Phase 6 platform. Prints PASS/FAIL per check and a summary.
# Usage: scripts/lab-verify.sh          (all checks)
#        scripts/lab-verify.sh chaos    (only the Chaos Mesh pod-kill test)
set -uo pipefail

PASS=0; FAIL=0; NEW_POD=""
LAB_SECRETS="${HOME}/.config/lab"
INGRESS="http://127.0.0.1:8080"
ok()   { echo "PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "FAIL  $*"; FAIL=$((FAIL+1)); }
http() { curl -s -o /dev/null -m 10 -w "%{http_code}" -H "Host: $1" "${INGRESS}$2"; }

check_apps() {
  echo "== ArgoCD applications"
  local apps; apps=$(kubectl -n argocd get applications -o jsonpath='{range .items[*]}{.metadata.name}={.status.sync.status}/{.status.health.status}{"\n"}{end}' 2>/dev/null)
  [ -z "$apps" ] && { bad "no ArgoCD applications found (did you run 'make gitops'?)"; return; }
  for want in root cert-manager monitoring loki alloy chaos-mesh podinfo; do
    local line; line=$(grep "^${want}=" <<<"$apps")
    if [ "${line#*=}" = "Synced/Healthy" ]; then ok "app ${want} Synced/Healthy"; else bad "app ${want}: ${line#*=}"; fi
  done
}

check_pods() {
  echo "== Pods"
  local broken; broken=$(kubectl get pods -A --no-headers 2>/dev/null | grep -vE "Running|Completed")
  if [ -z "$broken" ]; then ok "all pods Running/Completed"; else bad "pods not running:"; echo "$broken" | sed 's/^/      /'; fi
}

check_ingress() {
  echo "== Ingress (Traefik on ${INGRESS})"
  [ "$(http argocd.localhost /healthz)" = "200" ] && ok "argocd.localhost" || bad "argocd.localhost /healthz"
  [ "$(http grafana.localhost /api/health)" = "200" ] && ok "grafana.localhost" || bad "grafana.localhost /api/health"
  [ "$(http podinfo.localhost /healthz)" = "200" ] && ok "podinfo.localhost" || bad "podinfo.localhost /healthz"
}

check_grafana_datasources() {
  echo "== Grafana datasources (Prometheus metrics, Loki logs)"
  local pw; pw=$(cat "${LAB_SECRETS}/grafana_admin_password" 2>/dev/null) || { bad "no ${LAB_SECRETS}/grafana_admin_password (run 'make secrets')"; return; }
  local q
  q=$(curl -s -m 15 -u "admin:${pw}" -H "Host: grafana.localhost" \
      "${INGRESS}/api/datasources/proxy/uid/prometheus/api/v1/query?query=up%7Bjob%3D~%22.*podinfo.*%22%7D")
  if grep -q '"value":\[[^]]*,"1"\]' <<<"$q"; then ok "Prometheus scrapes podinfo (up=1)"; else bad "Prometheus has no up=1 for podinfo"; fi
  # podinfo only logs at startup, so look for the pod the chaos test just created (fresh logs
  # must travel pod -> Alloy -> Loki -> Grafana). Retry for up to 60 s to allow for shipping lag.
  local sel='{namespace="demo"}' what="namespace demo"
  [ -n "${NEW_POD:-}" ] && { sel="{namespace=\"demo\",pod=\"${NEW_POD}\"}"; what="new pod ${NEW_POD}"; }
  local now start found=""
  for _ in $(seq 1 12); do
    now=$(date +%s); start=$((now-900))
    q=$(curl -s -m 15 -u "admin:${pw}" -H "Host: grafana.localhost" -G \
        "${INGRESS}/api/datasources/proxy/uid/loki/loki/api/v1/query_range" \
        --data-urlencode "query=${sel}" --data-urlencode "start=${start}000000000" \
        --data-urlencode "end=${now}000000000" --data-urlencode 'limit=5')
    if grep -q '"values":\[\[' <<<"$q"; then found=1; break; fi
    sleep 5
  done
  if [ -n "$found" ]; then ok "Loki has logs from ${what} (last 15 min)"; else bad "Loki returned no logs for ${what} within 60 s"; fi
}

check_chaos() {
  echo "== Chaos Mesh pod-kill"
  local before after
  before=$(kubectl -n demo get pods -l app.kubernetes.io/name=podinfo -o jsonpath='{.items[*].metadata.name}' | tr ' ' '\n' | sort)
  kubectl apply -f chaos-experiments/pod-kill-podinfo.yaml >/dev/null || { bad "could not apply PodChaos"; return; }
  sleep 20
  kubectl -n demo wait --for=condition=Ready pod -l app.kubernetes.io/name=podinfo --timeout=90s >/dev/null 2>&1
  after=$(kubectl -n demo get pods -l app.kubernetes.io/name=podinfo -o jsonpath='{.items[*].metadata.name}' | tr ' ' '\n' | sort)
  kubectl delete -f chaos-experiments/pod-kill-podinfo.yaml >/dev/null 2>&1
  if [ "$before" != "$after" ] && [ "$(wc -l <<<"$after")" -ge 2 ]; then
    NEW_POD=$(comm -13 <(echo "$before") <(echo "$after") | head -n 1)   # used by the Loki check
    ok "a podinfo pod was killed and replaced ($(comm -13 <(echo "$before") <(echo "$after") | tr '\n' ' '))"
  else
    bad "pod list unchanged after pod-kill (check: kubectl -n chaos-mesh logs deploy/chaos-controller-manager)"
  fi
}

echo "homelab verify: $(date '+%Y-%m-%d %H:%M %Z')  context: $(kubectl config current-context 2>/dev/null)"
if [ "${1:-all}" = "chaos" ]; then
  check_chaos
else
  # chaos runs before the Loki check: it creates a fresh podinfo pod whose startup logs we look for
  check_apps; check_pods; check_ingress; check_chaos; check_grafana_datasources
fi
echo "== Summary: ${PASS} passed, ${FAIL} failed"
[ "$FAIL" -eq 0 ]
