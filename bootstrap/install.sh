#!/usr/bin/env bash
# Install Argo CD, then let it install everything else from Git.
set -euo pipefail

ARGOCD_VERSION=v3.6.7
REVISION=${REVISION:-main}
cd "$(dirname "$0")/.."

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
kubectl -n argocd rollout status deployment/argocd-repo-server deployment/argocd-server --timeout=5m
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=5m
sed "s|targetRevision: main|targetRevision: ${REVISION}|" bootstrap/root.yaml | kubectl apply -f -
