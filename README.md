![gitops-platform](assets/banner.svg)

[![platform](https://github.com/thesalmanahmd/gitops-platform/actions/workflows/platform.yml/badge.svg)](https://github.com/thesalmanahmd/gitops-platform/actions/workflows/platform.yml)

A small Kubernetes platform managed from Git. Argo CD installs Istio, admission policies and a demo app, then repairs anything that drifts.

```mermaid
flowchart TD
  G[Git repository] --> A[Argo CD]
  A --> I[Istio]
  A --> P[Admission policies]
  A --> D[Demo app]
  I -- strict mTLS --> D
  P -- rejects unsafe workloads --> D
```

## Run it

Needs Docker, [kind](https://kind.sigs.k8s.io) and kubectl.

```bash
git clone https://github.com/thesalmanahmd/gitops-platform.git
cd gitops-platform
kind create cluster --name platform
./bootstrap/install.sh
./bootstrap/verify.sh
```

Remove it with `kind delete cluster --name platform`.

## What gets verified

`verify.sh` runs in CI on a new kind cluster for every change to `main`. It checks that:

- the demo pods run with an Istio proxy
- the policy rejects a deployment that uses the `latest` tag
- a client in the mesh can read from the service, but cannot send a POST
- a client outside the mesh cannot connect
- Argo CD undoes a manual change

## Layout

| Path | Purpose |
|---|---|
| `bootstrap/` | Installs Argo CD and verifies the platform |
| `apps/` | One Argo CD application per component |
| `platform/policies/` | Rules for images, resources and privileges |
| `workloads/demo/` | Demo app, mTLS and access rules |
| `optional/monitoring.yaml` | Prometheus and Grafana. Not part of the CI test |

To add monitoring, run `kubectl apply -f optional/monitoring.yaml`.

## Where it fits

| Stage | Project |
|---|---|
| **DevSecOps:** build, scan and sign | [devsecops-pipeline](https://github.com/thesalmanahmd/devsecops-pipeline) |
| **DevOps:** deploy from Git and repair drift | This project |
| **AIOps:** diagnose and respond | [agentic-incident-response](https://github.com/thesalmanahmd/agentic-incident-response) |

Each one runs on its own.

## Before production

This is a single-cluster demo. A real platform also needs single sign-on, secret management, a highly available control plane, backups and restricted Argo CD projects.
