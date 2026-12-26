#!/usr/bin/env bash
# Prove that the platform does what the README says.
set -euo pipefail

echo "Waiting for Argo CD to create and sync the applications"
for name in istio-base istiod policies demo; do
  for _ in $(seq 60); do kubectl -n argocd get application "$name" >/dev/null 2>&1 && break; sleep 5; done
  kubectl -n argocd wait application "$name" --for=jsonpath='{.status.health.status}'=Healthy --timeout=8m
  kubectl -n argocd wait application "$name" --for=jsonpath='{.status.sync.status}'=Synced --timeout=5m
done
kubectl -n demo rollout status deployment/podinfo --timeout=5m

pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; exit 1; }

containers=$(kubectl -n demo get pods -l app=podinfo -o jsonpath='{.items[0].spec.containers[*].name} {.items[0].spec.initContainers[*].name}')
if [[ $containers != *istio-proxy* ]]; then fail "no Istio proxy found"; fi
pass "pods run with an Istio proxy"

if kubectl -n demo create deployment bad --image=nginx:latest >/tmp/denied 2>&1; then fail "policy accepted an unsafe deployment"; fi
if ! grep -q "latest tag is not allowed" /tmp/denied; then cat /tmp/denied; fail "unexpected rejection"; fi
pass "policy rejects the latest tag"

kubectl -n demo run inside --image=curlimages/curl:8.11.1 --restart=Never --command -- sleep 600
kubectl create namespace outside
kubectl -n outside run outside --image=curlimages/curl:8.11.1 --restart=Never --command -- sleep 600
kubectl -n demo wait pod/inside --for=condition=Ready --timeout=3m
kubectl -n outside wait pod/outside --for=condition=Ready --timeout=3m

if ! kubectl -n demo exec inside -c inside -- curl -fsS --retry 5 --retry-all-errors http://podinfo.demo/healthz >/dev/null; then fail "mesh client was blocked"; fi
pass "mesh client can call the service"
code=$(kubectl -n demo exec inside -c inside -- curl -s -o /dev/null -w '%{http_code}' -X POST http://podinfo.demo/echo)
if [[ $code != 403 ]]; then fail "POST returned $code"; fi
pass "mesh blocks methods that are not allowed"
# DNS must work first, otherwise a blocked request would prove nothing.
if ! kubectl -n outside exec outside -- nslookup podinfo.demo.svc.cluster.local >/dev/null; then fail "DNS lookup failed outside the mesh"; fi
if kubectl -n outside exec outside -- curl -fsS -m 5 http://podinfo.demo/healthz >/dev/null 2>&1; then fail "plain traffic got through"; fi
pass "strict mTLS blocks clients outside the mesh"

kubectl -n demo scale deployment/podinfo --replicas=1
for _ in $(seq 30); do [[ $(kubectl -n demo get deployment podinfo -o jsonpath='{.spec.replicas}') == 2 ]] && healed=1 && break; sleep 4; done
if [[ -z ${healed:-} ]]; then fail "drift was not repaired"; fi
pass "Argo CD repairs manual changes"
